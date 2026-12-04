import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/library/presentation/widgets/book_cover.dart';
import 'package:thaal/features/reader/presentation/opening_cover.dart';

import '../../support/fixtures.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required bool ready,
    bool reduceMotion = false,
    List<LibraryItem>? items,
    VoidCallback? onPageTap,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryItemsProvider.overrideWith(
            (ref) => Stream.value(
              items ?? [LibraryItem(book: sampleBook(), fileAvailable: true)],
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduceMotion),
            child: Stack(
              children: [
                Positioned.fill(
                  child: TextButton(
                    onPressed: onPageTap,
                    child: const Text('The page'),
                  ),
                ),
                Positioned.fill(
                  child: OpeningCoverOverlay(
                    bookId: 'book-1',
                    ready: ready,
                    background: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the book cover, announced as opening', (tester) async {
    await pump(tester, ready: false);

    expect(find.byType(BookCover), findsOneWidget);
    expect(find.bySemanticsLabel('Opening Sample Book'), findsOneWidget);
  });

  testWidgets('falls back to a spinner until the library has the book', (
    tester,
  ) async {
    await pump(tester, ready: false, items: const []);

    expect(find.byType(BookCover), findsNothing);
    expect(find.bySemanticsLabel('Opening'), findsOneWidget);
  });

  testWidgets('fades to the page once it is ready', (tester) async {
    await pump(tester, ready: false);
    await pump(tester, ready: true);

    // Part way through the fade, the cover is still there, fading.
    await tester.pump(OpeningCoverOverlay.fade ~/ 2);
    expect(find.byType(BookCover), findsOneWidget);
    final opacity = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.byType(BookCover),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(opacity.opacity.value, inExclusiveRange(0, 1));

    await tester.pumpAndSettle();
    expect(find.byType(BookCover), findsNothing);
  });

  testWidgets('with reduced motion, the page appears at once', (tester) async {
    await pump(tester, ready: false, reduceMotion: true);
    await pump(tester, ready: true, reduceMotion: true);
    await tester.pump();

    expect(find.byType(BookCover), findsNothing);
  });

  testWidgets('blocks taps until ready, then lets them through', (
    tester,
  ) async {
    var taps = 0;
    await pump(tester, ready: false, onPageTap: () => taps++);
    await tester.tap(find.text('The page'), warnIfMissed: false);
    expect(taps, 0);

    await pump(tester, ready: true, onPageTap: () => taps++);
    await tester.pumpAndSettle();
    await tester.tap(find.text('The page'));
    expect(taps, 1);
  });
}
