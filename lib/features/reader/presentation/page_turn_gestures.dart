import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Takes page-turn gestures away from the engine view below it, so the app
/// can animate the turn itself (UI/UX §7.4, page turns):
///
/// - A one-finger drag that starts moving within [claimWindow] of touching
///   down never reaches the engine. One that starts mainly sideways moves
///   the page with the finger ([onDrag]): towards the left for the next
///   page, towards the right for the previous one, assuming left-to-right
///   reading. Other drags are absorbed, so the page cannot pan; a sideways
///   swipe or fling at their end still turns the page ([onTurn]).
/// - A quick tap within [edgeWidth] of the left or right side turns the
///   page the same way and never reaches the engine.
/// - Everything else reaches the engine: taps in the middle (controls,
///   links, highlights), a finger held still past [claimWindow] (long-press
///   text selection) and multi-finger gestures (pinch zoom).
///
/// While [selecting] is true, nothing is taken, so selection handles can be
/// dragged; the next tap that reaches the engine ends the selection there
/// and sets it back to false.
///
/// This relies on [child] being an engine platform view that only receives
/// gestures no Flutter recognizer claims, which is how flutter_readium 0.9.0
/// creates its view (an empty `gestureRecognizers` set). Re-check this when
/// upgrading the plugin.
class PageTurnGestures extends StatelessWidget {
  const PageTurnGestures({
    super.key,
    required this.enabled,
    required this.edgeWidth,
    required this.onTurn,
    required this.child,
    this.onDrag,
    this.claimWindow,
    this.selecting,
  });

  /// Follows a sideways drag; without it, a drag turns the page at its end
  /// like a swipe.
  final PageDragHandler? onDrag;

  final bool enabled;

  /// Width of the tap strip at each side, for the available width.
  final double Function(double width) edgeWidth;

  /// How soon after touching down a drag must start to be taken; null
  /// takes drags whenever they start.
  final Duration? claimWindow;

  final ValueNotifier<bool>? selecting;
  final void Function(bool forward) onTurn;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The detector stays in the tree either way, so toggling it does not
    // recreate (and reload) the engine view below it.
    return LayoutBuilder(
      builder: (context, constraints) => RawGestureDetector(
        // Catches touches over the whole reading area, even where the
        // engine view draws nothing.
        behavior: HitTestBehavior.translucent,
        gestures: {
          if (enabled)
            PageTurnRecognizer:
                GestureRecognizerFactoryWithHandlers<PageTurnRecognizer>(
                  PageTurnRecognizer.new,
                  (recognizer) => recognizer
                    ..claimWindow = claimWindow
                    ..edgeWidth = edgeWidth(constraints.maxWidth)
                    ..areaWidth = constraints.maxWidth
                    ..selecting = selecting
                    ..onTurn = onTurn
                    ..onDrag = onDrag,
                ),
        },
        child: child,
      ),
    );
  }
}

/// Receives a sideways drag of the page.
abstract interface class PageDragHandler {
  /// Towards the next (true) or the previous (false) page.
  void start(bool forward);

  /// [dx]: how far the finger is from where the drag started, sideways.
  void update(double dx);

  /// [dx] as in [update]; [velocity]: sideways speed when let go, in points
  /// per second.
  void end(double dx, double velocity);
}

/// The recognizer behind [PageTurnGestures]. Visible for testing.
class PageTurnRecognizer extends OneSequenceGestureRecognizer {
  PageTurnRecognizer({super.debugOwner});

  /// A sideways move at least this long turns the page.
  static const double minSwipeDistance = 48;

  Duration? claimWindow;
  double edgeWidth = 0;
  double areaWidth = 0;
  ValueNotifier<bool>? selecting;
  void Function(bool forward)? onTurn;
  PageDragHandler? onDrag;

  int? _pointer;
  bool _dragging = false;
  Offset _start = Offset.zero;
  Offset _localStart = Offset.zero;
  bool _claimed = false;
  bool _windowClosed = false;
  Timer? _window;
  VelocityTracker? _velocity;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_pointer != null) {
      // A second finger: hand the gesture to the engine (pinch zoom).
      _release(_pointer!);
      return;
    }
    if (selecting?.value ?? false) {
      // Not tracked at all: the engine gets the touch as it is.
      _watchForSelectionEnd(event);
      return;
    }
    super.addAllowedPointer(event);
    _pointer = event.pointer;
    _start = event.position;
    _localStart = event.localPosition;
    _claimed = false;
    _windowClosed = false;
    _velocity = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
    final window = claimWindow;
    if (window != null) {
      _window = Timer(window, () {
        _windowClosed = true;
        // Held still: a long press for the engine (text selection).
        if (!_claimed && _pointer != null) _release(_pointer!);
      });
    }
  }

  /// While text is selected, a tap that reaches the engine clears the
  /// selection there; this notices it without joining the arena.
  void _watchForSelectionEnd(PointerDownEvent down) {
    final start = down.position;
    final slop = computeHitSlop(down.kind, gestureSettings);
    var moved = false;
    void route(PointerEvent event) {
      if (event is PointerMoveEvent &&
          (event.position - start).distance > slop) {
        moved = true;
      } else if (event is PointerUpEvent || event is PointerCancelEvent) {
        GestureBinding.instance.pointerRouter.removeRoute(down.pointer, route);
        if (event is PointerUpEvent && !moved) selecting?.value = false;
      }
    }

    GestureBinding.instance.pointerRouter.addRoute(down.pointer, route);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _pointer) return;
    if (event is PointerMoveEvent) {
      _velocity?.addPosition(event.timeStamp, event.position);
      final distance = (event.position - _start).distance;
      if (!_claimed &&
          !_windowClosed &&
          distance > computeHitSlop(event.kind, gestureSettings)) {
        _claimed = true;
        _window?.cancel();
        resolvePointer(event.pointer, GestureDisposition.accepted);
        final delta = event.position - _start;
        final drag = onDrag;
        if (drag != null && delta.dx.abs() >= delta.dy.abs()) {
          _dragging = true;
          drag.start(delta.dx < 0);
        }
      }
      if (_dragging) onDrag?.update(event.position.dx - _start.dx);
    } else if (event is PointerUpEvent) {
      if (_dragging) {
        final velocity = _velocity?.getVelocity().pixelsPerSecond.dx ?? 0;
        onDrag?.end(event.position.dx - _start.dx, velocity);
        _finish(event.pointer);
      } else if (_claimed) {
        _reportSwipe(event.position - _start);
        _finish(event.pointer);
      } else if (_edgeSide(_localStart) case final forward?) {
        resolvePointer(event.pointer, GestureDisposition.accepted);
        _finish(event.pointer);
        onTurn?.call(forward);
      } else {
        _release(event.pointer);
      }
    } else if (event is PointerCancelEvent) {
      // A drag cut short goes back (in _release).
      _release(event.pointer);
    }
  }

  /// True for the right strip (next page), false for the left one, null
  /// elsewhere.
  bool? _edgeSide(Offset local) {
    if (edgeWidth <= 0) return null;
    if (local.dx <= edgeWidth) return false;
    if (local.dx >= areaWidth - edgeWidth) return true;
    return null;
  }

  void _reportSwipe(Offset delta) {
    final velocity = _velocity?.getVelocity().pixelsPerSecond ?? Offset.zero;
    final sideways = delta.dx.abs() > delta.dy.abs();
    final far = delta.dx.abs() >= minSwipeDistance;
    final fling =
        velocity.dx.abs() >= kMinFlingVelocity &&
        velocity.dx.abs() > velocity.dy.abs();
    if (!sideways || !(far || fling)) return;
    final dx = far ? delta.dx : velocity.dx;
    onTurn?.call(dx < 0);
  }

  void _finish(int pointer) {
    stopTrackingPointer(pointer);
    _reset();
  }

  void _release(int pointer) {
    if (_dragging) onDrag?.end(0, 0);
    _dragging = false;
    resolvePointer(pointer, GestureDisposition.rejected);
    stopTrackingPointer(pointer);
    _reset();
  }

  void _reset() {
    _window?.cancel();
    _window = null;
    _pointer = null;
    _claimed = false;
    _dragging = false;
    _velocity = null;
  }

  @override
  void rejectGesture(int pointer) {
    if (pointer == _pointer && _dragging) onDrag?.end(0, 0);
    stopTrackingPointer(pointer);
    if (pointer == _pointer) _reset();
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  void dispose() {
    _window?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'page turn';
}
