import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/entities/pdf_page_text.dart';
import 'package:thaal/features/reader/presentation/pdf_text_selection_layer.dart';

/// Two words on one line of the page, as Android selects them: a single
/// point selects the word under it; two points select what lies between.
const _alpha = PdfPageRegion(0.1, 0.1, 0.3, 0.15);
const _beta = PdfPageRegion(0.5, 0.1, 0.7, 0.15);

bool _contains(PdfPageRegion box, PdfPagePoint point) =>
    box.left <= point.x &&
    point.x <= box.right &&
    box.top <= point.y &&
    point.y <= box.bottom;

void main() {
  late List<(PdfPagePoint, PdfPagePoint)> asked;
  late List<String> lookedUp;
  late List<String> quoted;
  late int copied;
  late ValueNotifier<bool> selecting;
  late List<String> clipboard;

  setUp(() {
    asked = [];
    lookedUp = [];
    quoted = [];
    copied = 0;
    selecting = ValueNotifier(false);
    clipboard = [];
  });
  tearDown(() => selecting.dispose());

  Future<PdfTextSelection?> select(
    PdfPagePoint start,
    PdfPagePoint stop,
  ) async {
    asked.add((start, stop));
    if (start == stop) {
      if (_contains(_alpha, start)) {
        return const PdfTextSelection(text: 'alpha', boxes: [_alpha]);
      }
      if (_contains(_beta, start)) {
        return const PdfTextSelection(text: 'beta', boxes: [_beta]);
      }
      return null;
    }
    final words = [
      if (start.x <= _alpha.right && stop.x >= _alpha.left) ('alpha', _alpha),
      if (start.x <= _beta.right && stop.x >= _beta.left) ('beta', _beta),
    ];
    if (words.isEmpty) return null;
    return PdfTextSelection(
      text: words.map((word) => word.$1).join(' '),
      boxes: [for (final word in words) word.$2],
    );
  }

  Future<void> show(WidgetTester tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 400,
            child: PdfTextSelectionLayer(
              page: const Rect.fromLTWH(0, 0, 400, 400),
              drawn: PdfPageRegion.whole,
              select: select,
              selecting: selecting,
              onLookUp: (selection) => lookedUp.add(selection.text),
              onQuote: (selection) => quoted.add(selection.text),
              onCopied: () => copied++,
            ),
          ),
        ),
      ),
    );
  }

  PdfTextSelectionLayerState layer(WidgetTester tester) =>
      tester.state(find.byType(PdfTextSelectionLayer));

  /// The middle of [box] on the 400-point page.
  Offset middleOf(PdfPageRegion box) => Offset(
    (box.left + box.right) / 2 * 400,
    (box.top + box.bottom) / 2 * 400,
  );

  Future<void> longPressAlpha(WidgetTester tester) async {
    await tester.longPressAt(middleOf(_alpha));
    await tester.pumpAndSettle();
  }

  testWidgets('a long press selects the word and shows its menu', (
    tester,
  ) async {
    await show(tester);
    await longPressAlpha(tester);

    expect(layer(tester).selectedText, 'alpha');
    expect(selecting.value, isTrue);
    expect(find.byKey(const ValueKey('pdf-selection-boxes')), findsOneWidget);
    expect(find.text('Look up'), findsOneWidget);
    expect(find.text('Save quote'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    // Nothing PDF does not support.
    expect(find.text('Highlight'), findsNothing);
  });

  testWidgets('a long press off the text selects nothing', (tester) async {
    await show(tester);
    await tester.longPressAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(layer(tester).selectedText, isNull);
    expect(selecting.value, isFalse);
    expect(find.text('Look up'), findsNothing);
  });

  testWidgets('each menu action passes the selection on and clears it', (
    tester,
  ) async {
    await show(tester);
    await longPressAlpha(tester);
    await tester.tap(find.text('Look up'));
    await tester.pumpAndSettle();
    expect(lookedUp, ['alpha']);
    expect(layer(tester).selectedText, isNull);
    expect(selecting.value, isFalse);

    await longPressAlpha(tester);
    await tester.tap(find.text('Save quote'));
    await tester.pumpAndSettle();
    expect(quoted, ['alpha']);

    await longPressAlpha(tester);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(clipboard, ['alpha']);
    expect(copied, 1);
    expect(find.text('Copy'), findsNothing);
  });

  testWidgets('a tap elsewhere clears the selection', (tester) async {
    await show(tester);
    await longPressAlpha(tester);
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(layer(tester).selectedText, isNull);
    expect(selecting.value, isFalse);
    expect(find.text('Look up'), findsNothing);
  });

  testWidgets('the page-turn gestures ending the selection clear it', (
    tester,
  ) async {
    await show(tester);
    await longPressAlpha(tester);
    selecting.value = false;
    await tester.pumpAndSettle();
    expect(layer(tester).selectedText, isNull);
    expect(find.text('Look up'), findsNothing);
  });

  testWidgets('dragging the end handle extends to whole words', (tester) async {
    await show(tester);
    await longPressAlpha(tester);
    asked.clear();

    final handle = find.byKey(const ValueKey(('pdf-selection-handle', 'stop')));
    final start = tester.getTopLeft(handle) + const Offset(22, 9);
    final drag = await tester.startGesture(start);
    // The finger holds the dot, just below the text it points at.
    final target = middleOf(_beta) + const Offset(0, 18);
    for (var step = 1; step <= 4; step++) {
      await drag.moveTo(Offset.lerp(start, target, step / 4)!);
      await tester.pump();
    }
    expect(find.text('Look up'), findsNothing); // Hidden while dragging.
    await drag.up();
    await tester.pumpAndSettle();

    expect(layer(tester).selectedText, 'alpha beta');
    // The word under the finger is found first, then the selection runs
    // from inside alpha's first letter to inside beta's last.
    final (from, to) = asked.last;
    expect(_contains(_alpha, from), isTrue);
    expect(from.x, lessThan(_alpha.left + 0.01));
    expect(_contains(_beta, to), isTrue);
    expect(to.x, greaterThan(_beta.right - 0.01));
    expect(find.text('Look up'), findsOneWidget);
  });

  testWidgets('touches map through the drawn part of a cropped page', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 400,
            height: 400,
            child: PdfTextSelectionLayer(
              // The drawing lies in the middle, showing the page's top left
              // quarter.
              page: const Rect.fromLTWH(100, 100, 200, 200),
              drawn: const PdfPageRegion(0, 0, 0.5, 0.5),
              select: select,
              selecting: selecting,
              onLookUp: (_) {},
              onQuote: (_) {},
              onCopied: () {},
            ),
          ),
        ),
      ),
    );
    // alpha's middle (0.2, 0.125) is at (0.4, 0.25) of the drawing.
    await tester.longPressAt(const Offset(100 + 0.4 * 200, 100 + 0.25 * 200));
    await tester.pumpAndSettle();
    expect(layer(tester).selectedText, 'alpha');
    final (point, _) = asked.single;
    expect(point.x, closeTo(0.2, 0.001));
    expect(point.y, closeTo(0.125, 0.001));
  });
}
