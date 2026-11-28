import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/features/reader/presentation/page_turn_gestures.dart';

/// Stands in for the engine's platform view: it never claims a gesture
/// itself and only gets one when every other recognizer gives way.
class _EngineStandIn extends OneSequenceGestureRecognizer {
  _EngineStandIn(this.log);

  final List<String> log;

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void acceptGesture(int pointer) => log.add('engine');

  @override
  void rejectGesture(int pointer) => log.add('blocked');

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'engine stand-in';
}

class _RecordingDrag implements PageDragHandler {
  _RecordingDrag(this.log);

  final List<String> log;
  final updates = <double>[];

  @override
  void start(bool forward) => log.add(forward ? 'drag next' : 'drag back');

  @override
  void update(double dx) => updates.add(dx);

  @override
  void end(double dx, double velocity) =>
      log.add('end ${dx.round()}${velocity == 0 ? '' : ' moving'}');
}

void main() {
  late List<String> log;

  setUp(() => log = []);

  // The test surface is 800 wide; the strips are 100 at each side.
  Future<void> pump(
    WidgetTester tester, {
    bool enabled = true,
    Duration? claimWindow,
    ValueNotifier<bool>? selecting,
    PageDragHandler? onDrag,
  }) {
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: PageTurnGestures(
          enabled: enabled,
          edgeWidth: (width) => width / 8,
          claimWindow: claimWindow,
          selecting: selecting,
          onDrag: onDrag,
          onTurn: (forward) => log.add(forward ? 'next' : 'previous'),
          child: RawGestureDetector(
            behavior: HitTestBehavior.opaque,
            gestures: {
              _EngineStandIn:
                  GestureRecognizerFactoryWithHandlers<_EngineStandIn>(
                    () => _EngineStandIn(log),
                    (_) {},
                  ),
            },
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }

  Future<void> drag(
    WidgetTester tester,
    Offset by, {
    Duration holdFirst = Duration.zero,
  }) async {
    final gesture = await tester.startGesture(const Offset(400, 300));
    await tester.pump(holdFirst);
    for (var i = 1; i <= 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      await gesture.moveTo(const Offset(400, 300) + by * (i / 10));
    }
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pump();
  }

  group('swipes', () {
    testWidgets('left turns to the next page; nothing pans', (tester) async {
      await pump(tester);
      await drag(tester, const Offset(-200, 30));
      expect(log, ['blocked', 'next']);
    });

    testWidgets('right turns to the previous page', (tester) async {
      await pump(tester);
      await drag(tester, const Offset(200, -30));
      expect(log, ['blocked', 'previous']);
    });

    testWidgets('a quick flick turns the page', (tester) async {
      await pump(tester);
      await tester.flingFrom(
        const Offset(400, 300),
        const Offset(-40, 0),
        1500,
      );
      await tester.pump();
      expect(log, ['blocked', 'next']);
    });

    testWidgets('vertical and short drags are absorbed without turning', (
      tester,
    ) async {
      await pump(tester);
      await drag(tester, const Offset(20, -200));
      await drag(tester, const Offset(-30, 0));
      expect(log, ['blocked', 'blocked']);
    });

    testWidgets('a drag that starts in time is taken', (tester) async {
      await pump(tester, claimWindow: const Duration(milliseconds: 250));
      await drag(
        tester,
        const Offset(-200, 0),
        holdFirst: const Duration(milliseconds: 100),
      );
      expect(log, ['blocked', 'next']);
    });

    testWidgets('a finger held still goes to the engine (long press)', (
      tester,
    ) async {
      await pump(tester, claimWindow: const Duration(milliseconds: 250));
      await drag(
        tester,
        const Offset(-200, 0),
        holdFirst: const Duration(milliseconds: 300),
      );
      expect(log, ['engine']);
    });

    testWidgets('without a window, a late drag is still taken', (tester) async {
      await pump(tester);
      await drag(
        tester,
        const Offset(-200, 0),
        holdFirst: const Duration(seconds: 1),
      );
      expect(log, ['blocked', 'next']);
    });
  });

  group('taps', () {
    testWidgets('in the right strip turn to the next page', (tester) async {
      await pump(tester);
      await tester.tapAt(const Offset(750, 300));
      expect(log, ['blocked', 'next']);
    });

    testWidgets('in the left strip turn to the previous page', (tester) async {
      await pump(tester);
      await tester.tapAt(const Offset(50, 300));
      expect(log, ['blocked', 'previous']);
    });

    testWidgets('in the middle reach the engine', (tester) async {
      await pump(tester);
      await tester.tapAt(const Offset(400, 300));
      await tester.tapAt(const Offset(150, 300));
      expect(log, ['engine', 'engine']);
    });
  });

  testWidgets('a second finger hands the gesture to the engine', (
    tester,
  ) async {
    await pump(tester);
    final first = await tester.startGesture(const Offset(400, 300));
    final second = await tester.startGesture(
      const Offset(400, 400),
      pointer: 2,
    );
    await first.moveTo(const Offset(400, 200));
    await second.moveTo(const Offset(400, 500));
    await first.up();
    await second.up();
    expect(log, ['engine', 'engine']);
  });

  testWidgets('when off, drags and edge taps reach the engine', (tester) async {
    await pump(tester, enabled: false);
    await drag(tester, const Offset(-200, 0));
    await tester.tapAt(const Offset(750, 300));
    expect(log, ['engine', 'engine']);
  });

  group('while text is selected', () {
    testWidgets('drags and edge taps reach the engine', (tester) async {
      final selecting = ValueNotifier(true);
      addTearDown(selecting.dispose);
      await pump(tester, selecting: selecting);
      await drag(tester, const Offset(-200, 0));
      expect(log, ['engine']);
      expect(selecting.value, isTrue);
    });

    testWidgets('a tap ends the selection, then turns work again', (
      tester,
    ) async {
      final selecting = ValueNotifier(true);
      addTearDown(selecting.dispose);
      await pump(tester, selecting: selecting);
      await tester.tapAt(const Offset(750, 300));
      expect(log, ['engine']);
      expect(selecting.value, isFalse);

      await tester.tapAt(const Offset(750, 300));
      expect(log, ['engine', 'blocked', 'next']);
    });
  });

  group('with a drag handler', () {
    testWidgets('a sideways drag is followed, then let go', (tester) async {
      final handler = _RecordingDrag(log);
      await pump(tester, onDrag: handler);
      await drag(tester, const Offset(-200, 10));
      expect(log, ['blocked', 'drag next', 'end -200']);
      expect(handler.updates.last, -200);
    });

    testWidgets('a fling reports its speed', (tester) async {
      await pump(tester, onDrag: _RecordingDrag(log));
      await tester.flingFrom(
        const Offset(400, 300),
        const Offset(-60, 0),
        1500,
      );
      expect(log, ['blocked', 'drag next', 'end -60 moving']);
    });

    testWidgets('towards the right is the previous page', (tester) async {
      await pump(tester, onDrag: _RecordingDrag(log));
      await drag(tester, const Offset(150, 0));
      expect(log, ['blocked', 'drag back', 'end 150']);
    });

    testWidgets('a mainly vertical drag is not followed', (tester) async {
      await pump(tester, onDrag: _RecordingDrag(log));
      await drag(tester, const Offset(10, -200));
      expect(log, ['blocked']);
    });

    testWidgets('a second finger ends the drag where it began', (tester) async {
      await pump(tester, onDrag: _RecordingDrag(log));
      final first = await tester.startGesture(const Offset(400, 300));
      await first.moveTo(const Offset(300, 300));
      final second = await tester.startGesture(
        const Offset(400, 400),
        pointer: 2,
      );
      await first.up();
      await second.up();
      expect(log, ['blocked', 'drag next', 'end 0', 'engine']);
    });

    testWidgets('edge taps still turn', (tester) async {
      await pump(tester, onDrag: _RecordingDrag(log));
      await tester.tapAt(const Offset(750, 300));
      expect(log, ['blocked', 'next']);
    });
  });
}
