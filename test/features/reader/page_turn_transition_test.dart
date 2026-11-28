import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/reader_preferences.dart';
import 'package:thaal/features/reader/presentation/page_curl.dart';
import 'package:thaal/features/reader/presentation/page_turn_transition.dart';

void main() {
  var closed = 0;
  final left = <String>[];
  late List<String> turns;
  late List<PageTurnTiming> timings;
  late ValueNotifier<Object> position;
  late GlobalKey<PageTurnTransitionState> key;

  setUp(() {
    turns = [];
    timings = [];
    closed = 0;
    left.clear();
    position = ValueNotifier(Object());
    key = GlobalKey();
  });

  tearDown(() => position.dispose());

  Future<void> pump(
    WidgetTester tester, {
    bool disableAnimations = false,
    bool overview = false,
    PageTurnStyle style = PageTurnStyle.slide,
    Duration engineSettle = Duration.zero,
    Widget? Function(int offset)? card,
    bool zoomWithCard = false,
  }) {
    return tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ValueListenableBuilder<Object>(
            valueListenable: position,
            builder: (context, value, _) => PageTurnTransition(
              key: key,
              position: value,
              settleTimeout: const Duration(seconds: 1),
              engineSettle: engineSettle,
              onTurn: (forward) async =>
                  turns.add(forward ? 'next' : 'previous'),
              onTimed: timings.add,
              overview: overview,
              zoomWithCard: zoomWithCard,
              style: style,
              overviewInsets: const EdgeInsets.only(top: 60, bottom: 100),
              // A previous page only for cover turns.
              card:
                  card ??
                  (offset) =>
                      offset == 1 ||
                          (offset == -1 && style == PageTurnStyle.cover)
                      ? ColoredBox(
                          key: ValueKey('card-$offset'),
                          color: const Color(0xFF00FF00),
                        )
                      : null,
              onCloseOverview: () => closed++,
              onLeft: (forward, picture) {
                left.add(forward ? 'next' : 'previous');
                picture.dispose();
              },
              child: const ColoredBox(
                key: Key('engine-view'),
                color: Color(0xFFFFFFFF),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Finder picture() => find.byKey(const ValueKey('page-turn-picture'));

  /// Starts a turn and lets the picture be taken (real async work).
  Future<void> startTurn(WidgetTester tester, bool forward) async {
    // Started on the fake clock, so its timeout follows pump; toImage
    // itself needs real time to finish.
    key.currentState!.turn(forward);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }

  /// Whether the live view is drawn through an opacity layer, which on
  /// the phone cost over 100 ms a frame.
  bool liveFaded(WidgetTester tester) => find
      .ancestor(
        of: find.byKey(const Key('engine-view')),
        matching: find.byType(Opacity),
      )
      .evaluate()
      .isNotEmpty;

  testWidgets('covers the view, turns under it, then slides it away', (
    tester,
  ) async {
    await pump(tester);
    await startTurn(tester, true);

    expect(turns, ['next']);
    expect(picture(), findsOneWidget);
    expect(key.currentState!.busy, isTrue);

    // The engine reports the new page.
    position.value = Object();
    // The first frame starts the slide's clock.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    // Mid-slide: the picture is on its way out to the left, the next
    // page's picture beside it; together they cover the live view, which
    // takes over once the slide has played.
    final mid = tester.getTopLeft(picture()).dx;
    expect(mid, lessThan(0));
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('card-1'))).dx,
      moreOrLessEquals(mid + 800),
    );
    expect(tester.getTopLeft(find.byKey(const Key('engine-view'))).dx, 0);
    expect(liveFaded(tester), isFalse);

    await tester.pumpAndSettle();
    expect(picture(), findsNothing);
    expect(tester.getTopLeft(find.byKey(const Key('engine-view'))).dx, 0);
    expect(key.currentState!.busy, isFalse);
    expect(timings.single.turned, isTrue);
  });

  testWidgets('a backward turn slides to the right', (tester) async {
    await pump(tester);
    await startTurn(tester, false);
    expect(turns, ['previous']);
    position.value = Object();
    // The first frame starts the slide's clock.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getTopLeft(picture()).dx, greaterThan(0));
    await tester.pumpAndSettle();
    expect(picture(), findsNothing);
  });

  testWidgets('when the page does not turn, the picture just goes', (
    tester,
  ) async {
    await pump(tester);
    // No picture of the previous page: the picture waits for the engine.
    await startTurn(tester, false);
    expect(picture(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(picture()).dx, 0);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(picture(), findsNothing);
    expect(timings.single.turned, isFalse);
    expect(key.currentState!.busy, isFalse);
  });

  testWidgets('with a picture of the next page, it slides at once', (
    tester,
  ) async {
    await pump(tester);
    await startTurn(tester, true);
    await tester.pumpAndSettle();
    // The next page's picture stands in while the engine turns.
    expect(tester.getTopLeft(picture()).dx, -800);
    expect(tester.getTopLeft(find.byKey(const ValueKey('card-1'))).dx, 0);

    position.value = Object();
    await tester.pumpAndSettle();
    expect(picture(), findsNothing);
    expect(timings.single.turned, isTrue);
  });

  testWidgets('and slides back when the page does not turn', (tester) async {
    await pump(tester);
    await startTurn(tester, true);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(picture(), findsNothing);
    expect(timings.single.turned, isFalse);
  });

  testWidgets('a turn asked for during one plays next', (tester) async {
    await pump(tester);
    await startTurn(tester, true);
    key.currentState!.turn(false);
    key.currentState!.turn(true);
    expect(turns, ['next']);

    position.value = Object();
    await tester.pumpAndSettle();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    // Only the latest request is kept.
    expect(turns, ['next', 'next']);
    expect(picture(), findsOneWidget);

    position.value = Object();
    await tester.pumpAndSettle();
    expect(picture(), findsNothing);
  });

  testWidgets('without animations, the engine turns on its own', (
    tester,
  ) async {
    await pump(tester, disableAnimations: true);
    key.currentState!.turn(true);
    await tester.pump();
    expect(turns, ['next']);
    expect(picture(), findsNothing);
    expect(timings, isEmpty);
    expect(key.currentState!.busy, isFalse);
  });

  testWidgets('hands over a picture of the page left', (tester) async {
    await pump(tester);
    await startTurn(tester, true);
    position.value = Object();
    await tester.pumpAndSettle();
    expect(left, ['next']);
  });

  group('following a finger', () {
    /// Starts a drag and lets the picture be taken.
    Future<void> startDrag(WidgetTester tester, bool forward) async {
      key.currentState!.dragStart(forward);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    Future<void> engineTurned(WidgetTester tester) async {
      position.value = Object();
      await tester.pump();
      await tester.pump();
    }

    testWidgets('the page moves with the finger, the next one beside it', (
      tester,
    ) async {
      await pump(tester);
      await startDrag(tester, true);
      // The engine turns at once, under the picture.
      expect(turns, ['next']);

      key.currentState!.dragUpdate(0.5);
      await tester.pump();
      expect(tester.getTopLeft(picture()).dx, moreOrLessEquals(-400));
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('card-1'))).dx,
        moreOrLessEquals(400),
      );

      key.currentState!.dragEnd(finish: true);
      await tester.pump();
      await engineTurned(tester);
      await tester.pumpAndSettle();
      expect(picture(), findsNothing);
      expect(key.currentState!.busy, isFalse);
      expect(timings.single.turned, isTrue);
      expect(left, ['next']);
    });

    testWidgets('let go early, the page goes back and the engine returns', (
      tester,
    ) async {
      await pump(tester);
      await startDrag(tester, true);
      key.currentState!.dragUpdate(0.1);
      await tester.pump();
      key.currentState!.dragEnd(finish: false);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(picture()).dx, 0);

      // The engine had turned: it is turned back, still under the picture.
      await engineTurned(tester);
      expect(turns, ['next', 'previous']);
      expect(picture(), findsOneWidget);

      await engineTurned(tester);
      await tester.pumpAndSettle();
      expect(picture(), findsNothing);
      expect(left, isEmpty);
      expect(key.currentState!.busy, isFalse);
    });

    testWidgets('a drag during a turn becomes the next turn if let go far', (
      tester,
    ) async {
      await pump(tester);
      await startTurn(tester, true);
      key.currentState!
        ..dragStart(false)
        ..dragUpdate(0.6)
        ..dragEnd(finish: true);
      // A drag cancelled during a turn does nothing.
      key.currentState!
        ..dragStart(true)
        ..dragEnd(finish: false);

      await engineTurned(tester);
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(turns, ['next', 'previous']);
      await engineTurned(tester);
      await tester.pumpAndSettle();
      expect(key.currentState!.busy, isFalse);
    });

    test('a quick flick decides; otherwise a quarter of the way', () {
      expect(PageTurnTransitionState.shouldFinish(0.1, 400), isTrue);
      expect(PageTurnTransitionState.shouldFinish(0.9, -400), isFalse);
      expect(PageTurnTransitionState.shouldFinish(0.3, 0), isTrue);
      expect(PageTurnTransitionState.shouldFinish(0.2, 100), isFalse);
    });
  });

  group('cover', () {
    Finder card(int offset) => find.byKey(ValueKey('card-$offset'));

    /// Paint order in the transition's stack: higher is on top.
    int layer(WidgetTester tester, Finder target) {
      final stack = tester.element(
        find.ancestor(of: picture(), matching: find.byType(Stack)).first,
      );
      Element? child;
      tester.element(target).visitAncestorElements((ancestor) {
        if (ancestor == stack) return false;
        child = ancestor;
        return true;
      });
      final children = <Element>[];
      stack.visitChildren(children.add);
      return children.indexOf(child!);
    }

    Future<void> midTurn(WidgetTester tester, bool forward) async {
      await pump(tester, style: PageTurnStyle.cover);
      await startTurn(tester, forward);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
    }

    testWidgets('forward, the page slides off over the next one', (
      tester,
    ) async {
      await midTurn(tester, true);
      expect(tester.getTopLeft(picture()).dx, lessThan(-100));
      expect(tester.getTopLeft(card(1)).dx, 0);
      expect(layer(tester, picture()), greaterThan(layer(tester, card(1))));

      position.value = Object();
      await tester.pumpAndSettle();
      expect(picture(), findsNothing);
      expect(tester.getTopLeft(find.byKey(const Key('engine-view'))).dx, 0);
    });

    testWidgets('back, the previous page slides in over this one', (
      tester,
    ) async {
      await midTurn(tester, false);
      expect(tester.getTopLeft(picture()).dx, 0);
      final x = tester.getTopLeft(card(-1)).dx;
      expect(x, inExclusiveRange(-800, 0));
      expect(layer(tester, card(-1)), greaterThan(layer(tester, picture())));

      position.value = Object();
      await tester.pumpAndSettle();
      expect(picture(), findsNothing);
      expect(tester.getTopLeft(find.byKey(const Key('engine-view'))).dx, 0);
    });

    testWidgets('the overview keeps sliding its cards', (tester) async {
      await pump(tester, style: PageTurnStyle.cover, overview: true);
      await tester.pumpAndSettle();
      await startTurn(tester, true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      final cardX = tester.getTopLeft(card(1)).dx;
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.getTopLeft(card(1)).dx, lessThan(cardX));
      position.value = Object();
      await tester.pumpAndSettle();
    });
  });

  group('curl', () {
    Finder curl() => find.byKey(const ValueKey('page-curl'));

    /// Pumps with the curl and waits for its shader to load.
    Future<void> pumpCurl(WidgetTester tester) async {
      await pump(tester, style: PageTurnStyle.curl);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    double progress(WidgetTester tester) =>
        tester.widget<PageCurl>(curl()).progress;

    testWidgets('forward, the page curls away over the next one', (
      tester,
    ) async {
      await pumpCurl(tester);
      await startTurn(tester, true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(progress(tester), inExclusiveRange(0, 1));
      expect(tester.widget<PageCurl>(curl()).page, isNotNull);
      // The next page waits, still, under it.
      expect(tester.getTopLeft(find.byKey(const ValueKey('card-1'))).dx, 0);

      position.value = Object();
      await tester.pumpAndSettle();
      expect(curl(), findsNothing);
      expect(key.currentState!.busy, isFalse);
      expect(timings.single.turned, isTrue);
    });

    testWidgets('back, a drawn previous page unrolls at once', (tester) async {
      await pump(
        tester,
        style: PageTurnStyle.curl,
        card: (offset) => ColoredBox(
          key: ValueKey('card-$offset'),
          color: const Color(0xFF00FF00),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      await startTurn(tester, false);
      // The previous page's card is laid out, then taken as the page to
      // unroll.
      for (var i = 0; i < 3; i++) {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      // Unrolling before the engine has reported the page.
      expect(tester.widget<PageCurl>(curl()).page, isNotNull);
      expect(progress(tester), inExclusiveRange(0, 1));

      position.value = Object();
      await tester.pumpAndSettle();
      expect(curl(), findsNothing);
      expect(picture(), findsNothing);
      expect(key.currentState!.busy, isFalse);
      expect(timings.single.turned, isTrue);
    });

    testWidgets('back, an undrawn page unrolls once the engine has it', (
      tester,
    ) async {
      // No previous page drawn (the harness draws one only for cover).
      await pumpCurl(tester);
      await startTurn(tester, false);
      // Nothing to unroll yet: the picture waits.
      await tester.pump(const Duration(milliseconds: 300));
      expect(picture(), findsOneWidget);
      expect(progress(tester), 1);

      position.value = Object();
      await tester.pump();
      await tester.pump();
      // The page turned to is pictured, then unrolls.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.widget<PageCurl>(curl()).page, isNotNull);
      expect(progress(tester), inExclusiveRange(0, 1));

      await tester.pumpAndSettle();
      expect(curl(), findsNothing);
      expect(picture(), findsNothing);
      expect(key.currentState!.busy, isFalse);
    });

    testWidgets('a finger drags the curl and can put the page back', (
      tester,
    ) async {
      await pumpCurl(tester);
      key.currentState!.dragStart(true);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      key.currentState!.dragUpdate(0.4);
      await tester.pump();
      expect(progress(tester), moreOrLessEquals(0.4));
      key.currentState!.dragEnd(finish: false);
      await tester.pumpAndSettle();
      expect(progress(tester), 0);
      position.value = Object();
      await tester.pump();
      await tester.pump();
      position.value = Object();
      await tester.pumpAndSettle();
      expect(turns, ['next', 'previous']);
      expect(curl(), findsNothing);
    });
  });

  group('no animation', () {
    testWidgets('the page is replaced once the new one is ready', (
      tester,
    ) async {
      await pump(tester, style: PageTurnStyle.none);
      // A picture of the next page is known, but nothing slides.
      await startTurn(tester, true);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getTopLeft(picture()).dx, 0);
      expect(find.byKey(const ValueKey('card-1')), findsNothing);

      position.value = Object();
      await tester.pump();
      await tester.pump();
      await tester.pump();
      expect(picture(), findsNothing);
      expect(key.currentState!.busy, isFalse);
      expect(timings.single.turned, isTrue);
    });

    testWidgets('a drag does not move the page; let go far, it turns', (
      tester,
    ) async {
      await pump(tester, style: PageTurnStyle.none);
      key.currentState!
        ..dragStart(true)
        ..dragUpdate(0.5);
      await tester.pump();
      expect(picture(), findsNothing);
      expect(turns, isEmpty);
      key.currentState!.dragEnd(finish: true);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(turns, ['next']);
      position.value = Object();
      await tester.pumpAndSettle();
      expect(picture(), findsNothing);
    });
  });

  group('while the engine settles', () {
    // The page the engine shows; the cards are counted from it, as the
    // reader screen does.
    late int page;
    Widget card(int offset) => ColoredBox(
      key: ValueKey('page-${page + offset}'),
      color: const Color(0xFF00FF00),
    );

    /// The engine reports the next page, but its own slide is still
    /// running: the turn has not landed.
    Future<void> engineReports(WidgetTester tester, int newPage) async {
      page = newPage;
      position.value = Object();
      await tester.pump();
    }

    /// Lets the still check see the view stop changing.
    Future<void> land(WidgetTester tester) async {
      for (var i = 0; i < 6 && key.currentState!.busy; i++) {
        await tester.pump(const Duration(milliseconds: 40));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pumpAndSettle();
      }
    }

    for (final style in [PageTurnStyle.cover, PageTurnStyle.curl]) {
      testWidgets('${style.name}: the page under is still the next one', (
        tester,
      ) async {
        page = 1;
        await pump(
          tester,
          style: style,
          engineSettle: const Duration(seconds: 1),
          card: card,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await startTurn(tester, true);
        expect(find.byKey(const ValueKey('page-2')), findsOneWidget);

        await engineReports(tester, 2);
        // Not the page after it.
        expect(find.byKey(const ValueKey('page-3')), findsNothing);
        expect(find.byKey(const ValueKey('page-2')), findsOneWidget);

        await land(tester);
        expect(key.currentState!.busy, isFalse);
      });

      testWidgets('${style.name}: reports out of order keep the next page', (
        tester,
      ) async {
        page = 1;
        await pump(
          tester,
          style: style,
          engineSettle: const Duration(seconds: 1),
          card: card,
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
        await startTurn(tester, true);

        // As seen on Android: the new page, the old one again, then the
        // new one, while the engine's own slide plays.
        for (final reported in [2, 1, 2]) {
          await engineReports(tester, reported);
          expect(find.byKey(const ValueKey('page-2')), findsOneWidget);
          expect(find.byKey(const ValueKey('page-1')), findsNothing);
          expect(find.byKey(const ValueKey('page-3')), findsNothing);
        }

        await land(tester);
        expect(key.currentState!.busy, isFalse);
      });
    }

    testWidgets('the turn lands only once its animation has played', (
      tester,
    ) async {
      page = 1;
      await pump(tester, engineSettle: const Duration(seconds: 1), card: card);
      await startTurn(tester, true);
      await engineReports(tester, 2);
      // While the slide plays the live view is covered, never faded.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.binding.hasScheduledFrame, isTrue);
      expect(picture(), findsOneWidget);
      expect(liveFaded(tester), isFalse);

      // Played: still waiting for the engine to settle, then landed.
      await tester.pumpAndSettle();
      expect(key.currentState!.busy, isTrue);
      await land(tester);
      expect(key.currentState!.busy, isFalse);
      expect(picture(), findsNothing);
    });

    testWidgets('the overview cards do not jump ahead', (tester) async {
      page = 5;
      await pump(
        tester,
        overview: true,
        engineSettle: const Duration(seconds: 1),
        card: card,
      );
      await tester.pumpAndSettle();
      double x(int page) =>
          tester.getCenter(find.byKey(ValueKey('page-$page'))).dx;
      final nextAt = x(6);
      await startTurn(tester, true);
      await tester.pumpAndSettle();
      // The cards have slid one along: page 6 is in the middle.
      final middle = tester.getCenter(find.byType(PageTurnTransition)).dx;
      expect(x(6), lessThan(nextAt));
      final slid = x(6);

      await engineReports(tester, 6);
      // Still the same card in the same place.
      expect(x(6), moreOrLessEquals(slid));
      expect(slid, moreOrLessEquals(middle, epsilon: 1));

      await land(tester);
      expect(key.currentState!.busy, isFalse);
    });
  });

  group('overview', () {
    Rect live(WidgetTester tester) =>
        tester.getRect(find.byKey(const Key('engine-view')));

    testWidgets('zooms the page into a card between the bars', (tester) async {
      await pump(tester);
      expect(live(tester), const Rect.fromLTWH(0, 0, 800, 600));
      await pump(tester, overview: true);
      await tester.pumpAndSettle();

      final card = live(tester);
      expect(card.width, lessThan(800));
      expect(card.top, greaterThanOrEqualTo(60));
      expect(card.bottom, lessThanOrEqualTo(500));
      // The next page's card sits to the right.
      expect(
        tester.getRect(find.byKey(const ValueKey('card-1'))).left,
        greaterThan(card.right),
      );

      await pump(tester);
      await tester.pumpAndSettle();
      expect(live(tester), const Rect.fromLTWH(0, 0, 800, 600));
    });

    group('with the page card while zooming', () {
      final engineView = find.byKey(const Key('engine-view'));
      final pageCard = find.byKey(const ValueKey('card-0'));
      Widget? card(int offset) => offset == 0
          ? const ColoredBox(key: ValueKey('card-0'), color: Color(0xFF0000FF))
          : null;

      Future<void> zoomHalfway(WidgetTester tester, bool overview) async {
        await pump(tester, overview: overview, card: card, zoomWithCard: true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
      }

      testWidgets('the card stands in for the live view, which is kept', (
        tester,
      ) async {
        await pump(tester, card: card, zoomWithCard: true);
        final view = tester.element(engineView);

        await zoomHalfway(tester, true);
        expect(pageCard, findsOneWidget);
        // Offstage: in the tree, not drawn.
        expect(engineView, findsNothing);
        expect(
          tester.element(
            find.byKey(const Key('engine-view'), skipOffstage: false),
          ),
          same(view),
        );

        // Once zoomed out, the live view is back.
        await tester.pumpAndSettle();
        expect(pageCard, findsNothing);
        expect(tester.element(engineView), same(view));

        await zoomHalfway(tester, false);
        expect(pageCard, findsOneWidget);
        expect(engineView, findsNothing);
        await tester.pumpAndSettle();
        expect(pageCard, findsNothing);
        expect(tester.element(engineView), same(view));
      });

      testWidgets('without a drawn card the live view zooms', (tester) async {
        await pump(tester, card: (_) => null, zoomWithCard: true);
        await pump(
          tester,
          overview: true,
          card: (_) => null,
          zoomWithCard: true,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(engineView, findsOneWidget);
      });

      testWidgets('not asked for, the live view zooms', (tester) async {
        await pump(tester, card: card);
        await pump(tester, overview: true, card: card);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(engineView, findsOneWidget);
        expect(pageCard, findsNothing);
      });
    });

    testWidgets('a tap on the card closes it; beside it turns', (tester) async {
      await pump(tester, overview: true);
      await tester.pumpAndSettle();
      await tester.tapAt(live(tester).center);
      expect(closed, 1);
      expect(turns, isEmpty);

      await tester.tapAt(Offset(live(tester).left / 2, 300));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(turns, ['previous']);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    });

    testWidgets('a swipe slides the cards before the engine has turned', (
      tester,
    ) async {
      await pump(tester, overview: true);
      await tester.pumpAndSettle();
      final start = live(tester);
      final next = tester.getRect(find.byKey(const ValueKey('card-1')));

      await tester.dragFrom(start.center, const Offset(-200, 0));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(turns, ['next']);
      await tester.pumpAndSettle();
      // The next page's card has moved to the middle; the live view is
      // hidden under the picture of the page turned from until the engine
      // reports the new page.
      expect(
        tester.getRect(find.byKey(const ValueKey('card-1'))).left,
        lessThan(next.left),
      );
      expect(live(tester), tester.getRect(picture()));
      expect(liveFaded(tester), isFalse);

      position.value = Object();
      await tester.pumpAndSettle();
      expect(live(tester), start);
      expect(picture(), findsNothing);
      expect(left, ['next']);
    });

    testWidgets('when the page does not turn, the cards slide back', (
      tester,
    ) async {
      await pump(tester, overview: true);
      await tester.pumpAndSettle();
      final start = live(tester);
      await tester.dragFrom(start.center, const Offset(-200, 0));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(live(tester), start);
      expect(picture(), findsNothing);
      expect(timings.single.turned, isFalse);
    });
  });
}
