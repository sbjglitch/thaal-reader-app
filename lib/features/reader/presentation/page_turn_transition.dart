import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../../domain/entities/reader_preferences.dart';
import 'page_curl.dart';
import 'page_turn_gestures.dart';

/// Shows the engine view [child] as the page, plays the app's own page
/// turns over it, and zooms it out into the page overview (UI/UX §7.3,
/// turning pages and page overview; READER_ENGINE_SPIKE.md finding 19).
///
/// The engine always animates its own turn and cannot follow a finger, so
/// a turn here:
///
/// 1. takes a picture of the page as shown and lays it over the view;
/// 2. asks the engine to turn ([onTurn]), out of sight under the picture;
/// 3. waits until [position] changes, meaning the new page is in place, or
///    [settleTimeout] passes, meaning the page did not turn (the end of
///    the book);
/// 4. slides the picture out and the live view in, then drops the picture.
///
/// In the overview ([overview]), the page is a card between the bars
/// ([overviewInsets]) with the pages beside it ([card]) on either side. A
/// turn slides the cards straight away and shows the live view once the
/// engine has turned. A tap on the middle card ends the overview
/// ([onCloseOverview]); a tap on a side card or a swipe turns the page.
///
/// How a reading turn moves ([style]) is one of [PageTurnStyle]; the
/// overview's cards always slide.
///
/// Turns asked for while one is playing are remembered (the latest only)
/// and played next. Without animations (accessibility settings), or when
/// the picture cannot be taken, the engine turns on its own.
class PageTurnTransition extends StatefulWidget {
  const PageTurnTransition({
    super.key,
    required this.position,
    required this.onTurn,
    required this.child,
    this.onTimed,
    this.onLeft,
    this.overview = false,
    this.overviewInsets = EdgeInsets.zero,
    this.surround = const Color(0x00000000),
    this.blankCard = const Color(0xFFFFFFFF),
    this.cardEdge = const Color(0x1F000000),
    this.style = PageTurnStyle.slide,
    this.pageShadow = const Color(0x40000000),
    this.card,
    this.centrePreview,
    this.zoomWithCard = false,
    this.onCloseOverview,
    this.settleTimeout = const Duration(seconds: 3),
    this.engineSettle = const Duration(milliseconds: 1500),
    this.duration = const Duration(milliseconds: 300),
  });

  /// Anything that changes, by identity, when the engine reports a new
  /// page.
  final Object? position;

  /// Asks the engine for the next (true) or previous (false) page.
  final Future<void> Function(bool forward) onTurn;

  /// Called after each animated turn with how long each step took, for
  /// tuning (no content).
  final void Function(PageTurnTiming timing)? onTimed;

  /// Called after an animated turn with a picture of the page that was
  /// left; the callee owns (and must dispose) it.
  final void Function(bool forward, ui.Image picture)? onLeft;

  final bool overview;

  /// Space the bars take at the top and bottom in the overview.
  final EdgeInsets overviewInsets;

  /// Colour around the cards in the overview.
  final Color surround;

  /// A card with no picture: the page colour.
  final Color blankCard;

  /// Thin edge around each card.
  final Color cardEdge;

  /// How a turn moves while reading.
  final PageTurnStyle style;

  /// The shadow a page casts on the one below it ([PageTurnStyle.cover]).
  final Color pageShadow;

  /// The picture of the page [offset] pages from the current one, if
  /// known; a blank card is shown otherwise.
  final Widget? Function(int offset)? card;

  /// Shown over the middle card instead of the page, while the scrubber
  /// is being dragged.
  final Widget? centrePreview;

  /// Whether the page's own card (`card(0)`), when there is one, is shown
  /// instead of the live view while zooming into or out of the overview.
  /// For a live view drawn through a layer (a colour filter): the layer's
  /// buffer would otherwise be reallocated on every frame of the zoom, as
  /// its size changes.
  final bool zoomWithCard;

  final VoidCallback? onCloseOverview;
  final Duration settleTimeout;

  /// The longest wait for the engine's own slide to finish after it
  /// reports the new page.
  final Duration engineSettle;
  final Duration duration;
  final Widget child;

  @override
  State<PageTurnTransition> createState() => PageTurnTransitionState();
}

/// How long the steps of one animated turn took.
final class PageTurnTiming {
  const PageTurnTiming({
    required this.capture,
    required this.settle,
    required this.turned,
  });

  /// Taking the picture of the page.
  final Duration capture;

  /// From asking the engine to turn until the new page was reported, or
  /// the timeout.
  final Duration settle;

  /// Whether the engine reported a new page.
  final bool turned;
}

class PageTurnTransitionState extends State<PageTurnTransition>
    with TickerProviderStateMixin {
  /// Height of the page card in the overview, as a share of the room
  /// between the bars at most.
  static const double maxCardScale = 0.8;
  static const double cardGap = 16;

  final _boundary = GlobalKey();

  /// The previous page's card, laid under the picture while a curl turns
  /// back, so it can be taken as the page to unroll ([_incomingFromCard]).
  final _cardBoundary = GlobalKey();
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: widget.overview ? 1 : 0,
  );

  ui.Image? _picture;
  bool _forward = true;
  bool _busy = false;
  bool? _pending;
  Completer<void>? _landed;
  bool _settling = false;

  /// Whether the turn playing is the overview's (cards slide first).
  bool _cardTurn = false;

  /// The page curl's shader, once loaded ([PageTurnStyle.curl]).
  PageCurlKit? _curl;
  bool _curlLoading = false;

  /// Whether the turn playing curls the page.
  bool _curlTurn = false;

  /// Turning back with the curl: a picture of the page turned to, taken
  /// once the engine shows it, to unroll over the current page.
  ui.Image? _incoming;
  Future<void>? _incomingTaken;

  /// Whether the engine shows the page being turned to. Until then the
  /// live view is hidden and a picture or blank page stands in for it.
  bool _turnLanded = false;

  /// The cards around the page turned from, taken as the turn starts and
  /// shown until it lands. While its own slide plays the engine reports
  /// pages out of order (the new one, the old one again, then the new
  /// one), so cards asked for then could be counted from either and show
  /// the wrong page. See [_card].
  Map<int, Widget?>? _fromCards;

  /// While a finger drives the turn: where it is, as a share of the way
  /// (0 to 1), and how it ended (true: finish, false: go back).
  double _dragShare = 0;
  Completer<bool>? _release;

  /// A drag that started while another turn was playing: played as a
  /// turn afterwards if it was let go as one.
  bool? _lateDrag;

  /// Whether a turn is playing; visible for testing.
  bool get busy => _busy;

  /// A finger moving the overview's cards: one card's spacing is the whole
  /// way.
  late final _cardDrag = PageTurnDrag(() => this, width: () => _cardSpacing);
  double _cardSpacing = 1;
  double? _cardDragFrom;
  double _cardDragDx = 0;
  bool _cardDragStarted = false;

  @override
  void initState() {
    super.initState();
    _loadCurl();
  }

  void _loadCurl() {
    if (widget.style != PageTurnStyle.curl || _curl != null || _curlLoading) {
      return;
    }
    _curlLoading = true;
    unawaited(
      PageCurlKit.load().then((kit) {
        _curlLoading = false;
        if (!mounted) {
          kit?.dispose();
          return;
        }
        setState(() => _curl = kit);
      }),
    );
  }

  @override
  void didUpdateWidget(PageTurnTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadCurl();
    if (!identical(oldWidget.position, widget.position)) {
      final landed = _landed;
      if (landed != null && !landed.isCompleted && !_settling) {
        // The engine reports the new page while its own slide is still
        // running; show the live view only once that has finished.
        _settling = true;
        unawaited(
          _waitUntilStill().whenComplete(() {
            _settling = false;
            if (!mounted || landed.isCompleted || _landed != landed) return;
            setState(() {
              _turnLanded = !_turnLanded;
              _fromCards = null;
            });
            _takeIncoming();
            landed.complete();
          }),
        );
      }
    }
    if (oldWidget.overview != widget.overview) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _zoom.value = widget.overview ? 1 : 0;
      } else if (widget.overview) {
        unawaited(_zoom.forward());
      } else {
        unawaited(_zoom.reverse());
      }
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    _zoom.dispose();
    _picture?.dispose();
    _incoming?.dispose();
    _curl?.dispose();
    final release = _release;
    if (release != null && !release.isCompleted) release.complete(false);
    super.dispose();
  }

  /// Turns to the next (true) or previous (false) page with the animation.
  void turn(bool forward) {
    if (_busy) {
      _pending = forward;
      return;
    }
    unawaited(_play(forward, dragged: false));
  }

  /// A finger started moving the page towards the next (true) or previous
  /// (false) page. Follow with [dragUpdate] and one [dragEnd].
  void dragStart(bool forward) {
    // Without an animation the page does not follow the finger; let go as
    // a turn, it turns.
    if (_busy ||
        MediaQuery.disableAnimationsOf(context) ||
        widget.style == PageTurnStyle.none) {
      _lateDrag = forward;
      return;
    }
    _lateDrag = null;
    _dragShare = 0;
    _release = Completer<bool>();
    unawaited(_play(forward, dragged: true));
  }

  /// How far the finger has moved the page, from 0 (where it was) to 1
  /// (all the way).
  void dragUpdate(double share) {
    if (_release == null) return;
    _dragShare = share.clamp(0.0, 1.0);
    if (_picture != null) _slide.value = _dragShare;
  }

  /// The finger was lifted: [finish] completes the turn, otherwise the
  /// page goes back.
  void dragEnd({required bool finish}) {
    final late = _lateDrag;
    _lateDrag = null;
    if (late != null) {
      if (finish) turn(late);
      return;
    }
    final release = _release;
    _release = null;
    if (release != null && !release.isCompleted) release.complete(finish);
  }

  /// Whether to finish a drag that has moved [share] of the way, let go at
  /// [velocity] (points per second, positive towards the turn).
  static bool shouldFinish(double share, double velocity) {
    if (velocity >= 300) return true;
    if (velocity <= -300) return false;
    return share >= 0.25;
  }

  Future<void> _play(bool forward, {required bool dragged}) async {
    _busy = true;
    final release = dragged ? _release : null;
    try {
      if (MediaQuery.disableAnimationsOf(context)) {
        await widget.onTurn(forward);
        return;
      }
      final timer = Stopwatch()..start();
      final picture = await _takePicture();
      final capture = timer.elapsed;
      if (!mounted) {
        picture?.dispose();
        return;
      }
      if (picture == null) {
        // No animation: turn on release, as a swipe.
        if (release == null || await release.future) {
          await widget.onTurn(forward);
        }
        return;
      }
      final cards = widget.overview;
      var landed = _landed = Completer<void>();
      setState(() {
        _picture = picture;
        _forward = forward;
        _cardTurn = cards;
        _curlTurn =
            !cards && widget.style == PageTurnStyle.curl && _curl != null;
        _turnLanded = false;
        _fromCards = {
          for (final offset
              in cards ? const [-2, -1, 1, 2] : [forward ? 1 : -1])
            offset: widget.card?.call(offset),
        };
        _slide.value = dragged ? _dragShare : 0;
      });
      timer.reset();
      // The engine turns at once, under the picture, so the new page is
      // ready sooner; a drag let go the other way turns it back.
      final turning = widget.onTurn(forward);
      Future<bool> arrived(Completer<void> landed) => landed.future
          .then((_) => true)
          .timeout(widget.settleTimeout, onTimeout: () => false);
      final finish = release == null || await release.future;
      if (!mounted) return;

      if (!finish) {
        await _slide.animateBack(0, duration: _remaining(_slide.value));
        await turning;
        if (await arrived(landed) && mounted) {
          landed = _landed = Completer<void>();
          await widget.onTurn(!forward);
          await arrived(landed);
        }
        return;
      }

      // Slide now when there is something to show for the new page (the
      // cards, or a finger already moving); otherwise hold the picture
      // until the engine has turned.
      // Unrolling the previous page needs a picture of it, taken from the
      // engine once it shows it.
      final unrolls = _curlTurn && !forward;
      // A drawn previous page unrolls at once; otherwise the page is taken
      // from the engine once it shows it.
      final unrollsNow = unrolls && await _incomingFromCard();
      if (!mounted) return;
      // No animation: the picture stays until the new page is ready, then
      // goes at once.
      final still = !cards && widget.style == PageTurnStyle.none;
      final standIn =
          !still &&
          (cards ||
              dragged ||
              unrollsNow ||
              (!unrolls && _card(forward ? 1 : -1) != null));
      var turned = false;
      if (standIn) {
        await _slide.animateTo(
          1,
          duration: _remaining(_slide.value),
          curve: dragged ? Curves.easeOut : Curves.easeOutCubic,
        );
        await turning;
        turned = await arrived(landed);
      } else {
        await turning;
        turned = await arrived(landed);
        if (turned && unrolls) await _incomingTaken;
        if (turned && mounted && !still) {
          await _slide.animateTo(1, curve: Curves.easeOutCubic);
        }
      }
      final settle = timer.elapsed;
      if (!mounted) return;
      if (!turned && _slide.value > 0) {
        // The engine did not turn (the end of the book): back to the page.
        await _slide.animateBack(0, duration: _remaining(_slide.value));
      }
      if (turned) widget.onLeft?.call(forward, picture.clone());
      widget.onTimed?.call(
        PageTurnTiming(capture: capture, settle: settle, turned: turned),
      );
    } finally {
      _landed = null;
      if (mounted) {
        final picture = _picture;
        final incoming = _incoming;
        setState(() {
          _picture = null;
          _incoming = null;
          _incomingTaken = null;
          _curlTurn = false;
          _cardTurn = false;
          _turnLanded = false;
          _fromCards = null;
          _slide.value = 0;
        });
        picture?.dispose();
        incoming?.dispose();
      }
      _busy = false;
      final next = _pending;
      _pending = null;
      if (next != null && mounted) unawaited(_play(next, dragged: false));
    }
  }

  /// Turning back with the curl: takes the page to unroll ([_incoming])
  /// from the previous page's card, when there is one, so the unroll need
  /// not wait for the engine. Whether it was taken.
  Future<bool> _incomingFromCard() async {
    if (_card(-1) == null) return false;
    // The card is laid out under the picture in the next frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return false;
    final boundary = _cardBoundary.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return false;
    final ui.Image image;
    try {
      image = await boundary.toImage(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
    } on Object {
      return false;
    }
    if (!mounted || _picture == null || _incomingTaken != null) {
      image.dispose();
      return false;
    }
    setState(() {
      _incoming = image;
      _incomingTaken = Future.value();
    });
    return true;
  }

  /// Turning back with the curl, once the engine first shows the page
  /// turned to: takes the picture to unroll ([_incoming]).
  void _takeIncoming() {
    if (!_curlTurn || _forward || _incomingTaken != null) return;
    final picture = _picture;
    _incomingTaken = _takePicture().then((image) {
      if (!mounted || _picture != picture || picture == null) {
        image?.dispose();
        return;
      }
      setState(() => _incoming = image);
    });
  }

  /// Waits until the live view stops changing: the engine's own slide has
  /// ended. Watches tiny pictures of it, at most [engineSettle], once the
  /// turn's own animation has played: each picture draws the engine view
  /// again, and on the phone that made the animation drop frames.
  Future<void> _waitUntilStill() async {
    await _animationPlayed();
    if (!mounted || widget.engineSettle <= Duration.zero) return;
    await _watchUntilStill();
  }

  /// Until no finger moves the page and the turn's animation has stopped.
  Future<void> _animationPlayed() async {
    while (mounted) {
      final release = _release;
      if (release != null) {
        await release.future;
      } else if (_slide.isAnimating) {
        final stopped = Completer<void>();
        void listener(AnimationStatus _) {
          if (!_slide.isAnimating && !stopped.isCompleted) stopped.complete();
        }

        _slide.addStatusListener(listener);
        await stopped.future;
        _slide.removeStatusListener(listener);
      } else {
        return;
      }
    }
  }

  Future<void> _watchUntilStill() async {
    final limit = Stopwatch()..start();
    int? last;
    var still = 0;
    while (mounted && limit.elapsed < widget.engineSettle) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      final boundary = _boundary.currentContext?.findRenderObject();
      if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return;
      final int fingerprint;
      try {
        final image = await boundary.toImage(pixelRatio: 0.06);
        final bytes = await image.toByteData();
        image.dispose();
        if (bytes == null) return;
        fingerprint = Object.hashAll(bytes.buffer.asUint8List());
      } on Object {
        return;
      }
      still = fingerprint == last ? still + 1 : 0;
      last = fingerprint;
      if (still >= 2) return;
    }
  }

  /// Time for the rest of a slide that is [done] of the way through.
  Duration _remaining(double done) {
    final share = (1 - done).clamp(0.0, 1.0);
    final ms = (widget.duration.inMilliseconds * share).round();
    return Duration(milliseconds: math.max(ms, 120));
  }

  Future<ui.Image?> _takePicture() async {
    final boundary = _boundary.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return null;
    try {
      return await boundary.toImage(
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
    } on Object {
      // Nothing to show: the engine turns with its own animation.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // The live view keeps its place in the tree in every state, so the
    // engine view is never recreated.
    final live = RepaintBoundary(key: _boundary, child: widget.child);
    return ClipRect(
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: Listenable.merge([_slide, _zoom]),
          builder: (context, live) => _layout(constraints.biggest, live!),
          child: live,
        ),
      ),
    );
  }

  Widget _layout(Size size, Widget live) {
    final picture = _picture;
    final zoom = Curves.easeInOut.transform(_zoom.value);
    final geometry = _CardGeometry.of(size, widget.overviewInsets, zoom);
    // Curves are applied by the animations, so a finger maps directly.
    final t = _slide.value;
    final step = _forward ? -1.0 : 1.0;
    final turning = picture != null;
    final curlKit = _curl;
    final curl = turning && _curlTurn && curlKit != null;
    // Curl falls back to cover where its shader is missing.
    final cover =
        turning &&
        !_cardTurn &&
        !curl &&
        (widget.style == PageTurnStyle.cover ||
            widget.style == PageTurnStyle.curl);
    // Cover: only the page on top moves, the old one going forward and the
    // new one going back.
    final newOnTop = cover && !_forward;

    // Where things sit, in card widths from the middle.
    final double pictureSlot;
    if (!turning || newOnTop || curl) {
      pictureSlot = 0;
    } else {
      pictureSlot = step * t;
    }
    // Where the new page sits while reading: beside the old one, or still
    // under it (cover, forward).
    final incomingSlot = (cover || curl) && _forward ? 0.0 : step * t - step;
    final stripOffset = turning && _cardTurn ? step * t : 0.0;
    // The page turned to comes in from the side; in the overview the
    // cards are those of the new page once the engine has turned, one
    // slot further along.
    final double liveSlot;
    if (!turning) {
      liveSlot = 0;
    } else if (_cardTurn) {
      liveSlot = (_turnLanded ? -step : 0) + stripOffset;
    } else if (curl) {
      // Under the curling page, or (turning back) under the picture until
      // the turn ends.
      liveSlot = 0;
    } else {
      liveSlot = _turnLanded ? incomingSlot : 0;
    }
    final base = _cardTurn && _turnLanded ? -step : 0.0;
    final showCards = zoom > 0 || _cardTurn;
    final zoomCard = widget.zoomWithCard && !turning && zoom > 0 && zoom < 1
        ? _card(0)
        : null;
    // Reading: the new page's picture (or a blank page) until it is ready.
    final showStandIn =
        turning &&
        !_cardTurn &&
        !_turnLanded &&
        !(curl && !_forward) &&
        widget.style != PageTurnStyle.none;
    final standIn = showStandIn ? _card(_forward ? 1 : -1) : null;
    // Curling back: the previous page, under the picture, until it has
    // been taken to unroll.
    final unrollCard = curl && !_forward && !_turnLanded && _incoming == null
        ? _card(-1)
        : null;
    // The shadow of the page on top, fading in and out at the ends so it
    // is never seen on its own at the edge.
    final shadowStrength = cover ? math.min(1.0, 8 * math.min(t, 1 - t)) : 0.0;
    final shadow = widget.pageShadow.withValues(
      alpha: widget.pageShadow.a * shadowStrength,
    );

    final Widget? pictureLayer;
    if (picture == null) {
      pictureLayer = null;
    } else if (curl && _forward) {
      pictureLayer = IgnorePointer(
        key: const ValueKey('page-turn-picture-layer'),
        child: PageCurl(
          key: const ValueKey('page-curl'),
          kit: curlKit,
          progress: t,
          page: picture,
          paper: widget.blankCard,
          shadow: widget.pageShadow,
        ),
      );
    } else {
      pictureLayer = IgnorePointer(
        key: const ValueKey('page-turn-picture-layer'),
        child: geometry.place(
          pictureSlot,
          _shadowed(
            newOnTop ? null : shadow,
            _framed(
              ColoredBox(
                color: widget.blankCard,
                child: RawImage(
                  key: const ValueKey('page-turn-picture'),
                  image: picture,
                  fit: BoxFit.fill,
                ),
              ),
              zoom: zoom,
            ),
          ),
        ),
      );
    }
    // Turning back with the curl: the page turned to unrolls over the
    // picture (plain paper until it has been taken).
    final unrollLayer = curl && !_forward
        ? IgnorePointer(
            child: PageCurl(
              key: const ValueKey('page-curl'),
              kit: curlKit,
              progress: 1 - t,
              page: _incoming,
              paper: widget.blankCard,
              shadow: widget.pageShadow,
            ),
          )
        : null;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (showCards) ...[
          // A faded colour, not an opacity layer, which costs a layer of
          // its own every frame.
          ColoredBox(
            color: widget.surround.withValues(alpha: widget.surround.a * zoom),
          ),
          for (final offset in const [-2, -1, 1, 2])
            geometry.place(offset + base + stripOffset, _frame(_card(offset))),
        ],
        // Turning back with cover, the new page goes over the old one.
        if (newOnTop) ?pictureLayer,
        // Keyed: cards come and go around it, and the engine view inside
        // must never be recreated.
        geometry.place(
          key: const ValueKey('live-page'),
          liveSlot,
          // While a turn has not landed the live view is hidden by being
          // covered (the picture, the page standing in), never by opacity:
          // drawing the engine view through an opacity layer cost over
          // 100 ms a frame on the phone (Perfetto trace, 27 Nov 2026).
          // The page colour shows in any space the view leaves (EPUB's top
          // and bottom margins), as it does on the Scaffold.
          _shadowed(
            newOnTop && _turnLanded ? shadow : null,
            _framed(
              ColoredBox(
                color: widget.blankCard,
                // The live view stays first in the same widgets whether
                // or not the zoom's card is over it, so it is never
                // recreated; offstage, it is not drawn at all.
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Offstage(offstage: zoomCard != null, child: live),
                    ?zoomCard,
                  ],
                ),
              ),
              zoom: zoom,
            ),
          ),
        ),
        if (turning && !_cardTurn && !_turnLanded)
          IgnorePointer(
            child: geometry.place(
              incomingSlot,
              _shadowed(newOnTop ? shadow : null, _frame(standIn, zoom: zoom)),
            ),
          ),
        if (unrollCard != null)
          IgnorePointer(
            child: geometry.place(
              0,
              RepaintBoundary(
                key: _cardBoundary,
                child: ColoredBox(color: widget.blankCard, child: unrollCard),
              ),
            ),
          ),
        if (!newOnTop) ?pictureLayer,
        ?unrollLayer,
        if (widget.centrePreview case final preview? when picture == null)
          geometry.place(0, _frame(preview)),
        if (widget.overview)
          _OverviewGestures(
            geometry: geometry,
            onClose: () => widget.onCloseOverview?.call(),
            onTurn: turn,
            onDragStart: (x) {
              _cardSpacing = geometry.spacing;
              _cardDragFrom = x;
              _cardDragDx = 0;
              _cardDragStarted = false;
            },
            onDragUpdate: (x) {
              final from = _cardDragFrom;
              if (from == null) return;
              _cardDragDx = x - from;
              if (!_cardDragStarted && _cardDragDx != 0) {
                _cardDragStarted = true;
                _cardDrag.start(_cardDragDx < 0);
              }
              if (_cardDragStarted) _cardDrag.update(_cardDragDx);
            },
            onDragEnd: (velocity) {
              if (_cardDragStarted) _cardDrag.end(_cardDragDx, velocity);
              _cardDragFrom = null;
              _cardDragStarted = false;
            },
          ),
      ],
    );
  }

  /// The card [offset] pages from the page the layout is drawn around:
  /// the page turned from until the turn lands, the new one after.
  Widget? _card(int offset) {
    final from = _fromCards;
    if (from != null && from.containsKey(offset)) return from[offset];
    return widget.card?.call(offset);
  }

  /// [page] casting [shadow] to its right, onto the page below. Always the
  /// same widgets, so the live view is never moved in the tree.
  Widget _shadowed(Color? shadow, Widget page) => DecoratedBox(
    position: DecorationPosition.background,
    decoration: BoxDecoration(
      boxShadow: [
        if (shadow != null && shadow.a > 0)
          BoxShadow(color: shadow, blurRadius: 18, offset: const Offset(8, 0)),
      ],
    ),
    child: page,
  );

  /// A card: [content] or the blank page colour, with a thin edge that
  /// shows as far as [zoom] (none while reading).
  Widget _frame(Widget? content, {double zoom = 1}) => DecoratedBox(
    decoration: BoxDecoration(color: widget.blankCard),
    position: DecorationPosition.background,
    child: _framed(content ?? const SizedBox.expand(), zoom: zoom),
  );

  /// [content] with the card's thin edge, shown as the page zooms out.
  /// The same widgets at every zoom, so the live view is never moved in
  /// the tree.
  Widget _framed(Widget content, {required double zoom}) {
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(
          color: widget.cardEdge.withValues(alpha: widget.cardEdge.a * zoom),
          width: 2,
        ),
      ),
      child: content,
    );
  }
}

/// Where the page card sits: full size when reading, scaled down between
/// the bars in the overview, and the cards beside it.
class _CardGeometry {
  const _CardGeometry(this.size, this.scale, this.centreShift, this.spacing);

  factory _CardGeometry.of(Size size, EdgeInsets insets, double zoom) {
    const gap = PageTurnTransitionState.cardGap;
    final room = size.height - insets.vertical - 2 * gap;
    final cardScale = size.height <= 0
        ? 1.0
        : math.max(
            0.1,
            math.min(PageTurnTransitionState.maxCardScale, room / size.height),
          );
    final scale = ui.lerpDouble(1, cardScale, zoom)!;
    final roomCentre = insets.top + gap + room / 2;
    final shift = ui.lerpDouble(0, roomCentre - size.height / 2, zoom)!;
    final spacing = size.width * scale + gap * zoom;
    return _CardGeometry(size, scale, shift, spacing);
  }

  final Size size;
  final double scale;
  final double centreShift;

  /// From one card's middle to the next.
  final double spacing;

  /// The middle card's rectangle.
  Rect get centre => Rect.fromCenter(
    center: size.center(Offset.zero).translate(0, centreShift),
    width: size.width * scale,
    height: size.height * scale,
  );

  Widget place(double slot, Widget card, {Key? key}) => Transform(
    key: key,
    transform: Matrix4.translationValues(slot * spacing, centreShift, 0)
      ..multiply(_scaleAboutCentre),
    child: card,
  );

  Matrix4 get _scaleAboutCentre {
    final c = size.center(Offset.zero);
    return Matrix4.translationValues(c.dx, c.dy, 0)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// Taps and swipes over the overview; nothing reaches the engine.
class _OverviewGestures extends StatelessWidget {
  const _OverviewGestures({
    required this.geometry,
    required this.onClose,
    required this.onTurn,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final _CardGeometry geometry;
  final VoidCallback onClose;
  final void Function(bool forward) onTurn;
  final ValueChanged<double> onDragStart;
  final ValueChanged<double> onDragUpdate;

  /// With the sideways speed, in points per second.
  final ValueChanged<double> onDragEnd;

  @override
  Widget build(BuildContext context) {
    final centre = geometry.centre;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Screen readers use the buttons below instead.
          excludeFromSemantics: true,
          onTapUp: (details) {
            final x = details.localPosition.dx;
            if (x < centre.left) {
              onTurn(false);
            } else if (x > centre.right) {
              onTurn(true);
            } else {
              onClose();
            }
          },
          // The cards follow the finger.
          onHorizontalDragStart: (details) =>
              onDragStart(details.localPosition.dx),
          onHorizontalDragUpdate: (details) =>
              onDragUpdate(details.localPosition.dx),
          onHorizontalDragEnd: (details) =>
              onDragEnd(details.velocity.pixelsPerSecond.dx),
          onHorizontalDragCancel: () => onDragEnd(0),
        ),
        // Screen readers: the cards as buttons.
        Positioned.fromRect(
          rect: centre,
          child: Semantics(
            button: true,
            label: 'Back to reading',
            onTap: onClose,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: 0,
          top: centre.top,
          width: math.max(0, centre.left),
          height: centre.height,
          child: Semantics(
            button: true,
            label: 'Previous page',
            onTap: () => onTurn(false),
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: centre.right,
          top: centre.top,
          right: 0,
          height: centre.height,
          child: Semantics(
            button: true,
            label: 'Next page',
            onTap: () => onTurn(true),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}

/// Hands a finger's sideways drag to a [PageTurnTransitionState], as a
/// share of [width] (the page's width by default).
class PageTurnDrag implements PageDragHandler {
  PageTurnDrag(this._turner, {double Function()? width}) : _widthOf = width;

  final PageTurnTransitionState? Function() _turner;
  final double Function()? _widthOf;
  bool _forward = true;

  double get _width {
    final width = _widthOf?.call() ?? _turner()?.context.size?.width ?? 0;
    return width > 0 ? width : 1;
  }

  /// Positive when moving towards the turn.
  double _towards(double dx) => _forward ? -dx : dx;

  @override
  void start(bool forward) {
    _forward = forward;
    _turner()?.dragStart(forward);
  }

  @override
  void update(double dx) => _turner()?.dragUpdate(_towards(dx) / _width);

  @override
  void end(double dx, double velocity) {
    final share = _towards(dx) / _width;
    _turner()?.dragEnd(
      finish: PageTurnTransitionState.shouldFinish(share, _towards(velocity)),
    );
  }
}
