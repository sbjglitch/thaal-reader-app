import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/features/library/application/book_editing.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/library/presentation/book_details_screen.dart';
import 'package:thaal/features/library/presentation/widgets/book_cover.dart';
import 'package:thaal/services/library/book_removal_service.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/screen_sizes.dart';

class _FakeRemoval implements BookRemovalService {
  final removed = <String>[];
  bool fail = false;

  @override
  Future<void> removeBook(String bookId) async {
    if (fail) throw StateError('fake');
    removed.add(bookId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeEditor implements BookEditor {
  final statuses = <(String, ReadingStatus)>[];
  bool fail = false;

  @override
  Future<void> setReadingStatus(String bookId, ReadingStatus status) async {
    if (fail) throw const DatabaseError(DatabaseErrorKind.failure, 'fake');
    statuses.add((bookId, status));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeRemoval removal;
  late _FakeEditor editor;

  setUp(() {
    removal = _FakeRemoval();
    editor = _FakeEditor();
  });

  Future<void> pump(WidgetTester tester, List<LibraryItem> items) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryItemsProvider.overrideWith((ref) => Stream.value(items)),
          bookRemovalServiceProvider.overrideWithValue(removal),
          bookEditorProvider.overrideWithValue(editor),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const BookDetailsScreen(bookId: 'book-1'),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows the book information', (tester) async {
    await pump(tester, [LibraryItem(book: sampleBook(), fileAvailable: true)]);
    await expectAccessible(tester);

    // Once on the drawn cover, once as the heading.
    final onCover = find.descendant(
      of: find.byType(BookCover),
      matching: find.text('Sample Book'),
    );
    expect(onCover, findsOneWidget);
    expect(find.text('Sample Book'), findsNWidgets(2));
    expect(find.text('A. Author, B. Author'), findsOneWidget);
    expect(find.text('Start reading'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('1.0 KB'), 200);
    expect(find.text('EPUB'), findsOneWidget);
    expect(find.text('1.0 KB'), findsOneWidget);
    expect(find.text('Not started'), findsOneWidget);
    expect(find.byTooltip('Edit details'), findsOneWidget);
    expect(find.text('Change cover'), findsOneWidget);
    expect(find.textContaining('file for this book is missing'), findsNothing);
  });

  testWidgets('explains a missing file', (tester) async {
    await pump(tester, [LibraryItem(book: sampleBook(), fileAvailable: false)]);
    expect(
      find.textContaining('file for this book is missing'),
      findsOneWidget,
    );
  });

  testWidgets('an unknown book shows a recoverable state', (tester) async {
    await pump(tester, const []);
    expect(find.text('Book not found'), findsOneWidget);
  });

  testWidgets('remove asks first; cancel changes nothing', (tester) async {
    await pump(tester, [LibraryItem(book: sampleBook(), fileAvailable: true)]);

    await tester.scrollUntilVisible(find.text('Remove from library'), 200);
    await tester.tap(find.text('Remove from library'));
    await tester.pumpAndSettle();
    expect(find.text('Remove from library?'), findsOneWidget);
    expect(find.textContaining('original file on your device'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(removal.removed, isEmpty);
  });

  testWidgets('confirming removes the book', (tester) async {
    await pump(tester, [LibraryItem(book: sampleBook(), fileAvailable: true)]);

    await tester.scrollUntilVisible(find.text('Remove from library'), 200);
    await tester.tap(find.text('Remove from library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(removal.removed, ['book-1']);
  });

  testWidgets('a failed removal is reported', (tester) async {
    removal.fail = true;
    await pump(tester, [LibraryItem(book: sampleBook(), fileAvailable: true)]);

    await tester.scrollUntilVisible(find.text('Remove from library'), 200);
    await tester.tap(find.text('Remove from library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();

    expect(
      find.text('The book could not be removed. Nothing was changed.'),
      findsOneWidget,
    );
  });

  testWidgets('a book being read shows its progress under the button', (
    tester,
  ) async {
    await pump(tester, [
      LibraryItem(
        book: sampleBook().copyWith(readingStatus: ReadingStatus.reading),
        fileAvailable: true,
        progression: 0.34,
      ),
    ]);

    expect(find.text('Continue reading'), findsOneWidget);
    expect(find.text('34% read'), findsOneWidget);
    // The cover sits above the title, centred.
    final cover = tester.getRect(find.byType(BookCover));
    final title = tester.getRect(find.text('Sample Book').last);
    expect(cover.bottom, lessThanOrEqualTo(title.top));
    expect(cover.center.dx, moreOrLessEquals(title.center.dx, epsilon: 1));
  });

  testWidgets('the reading status shows the current one and saves a choice', (
    tester,
  ) async {
    await pump(tester, [
      LibraryItem(
        book: sampleBook().copyWith(readingStatus: ReadingStatus.reading),
        fileAvailable: true,
      ),
    ]);
    final choice = find.byType(SegmentedButton<ReadingStatus>);
    await tester.scrollUntilVisible(choice, 200);
    expect(tester.widget<SegmentedButton<ReadingStatus>>(choice).selected, {
      ReadingStatus.reading,
    });

    await tester.tap(find.text('Finished'));
    await tester.pump();
    expect(editor.statuses, [('book-1', ReadingStatus.finished)]);

    await tester.tap(find.text('Not started'));
    await tester.pump();
    expect(editor.statuses.last, ('book-1', ReadingStatus.unread));
  });

  testWidgets('a status that cannot be saved says so', (tester) async {
    editor.fail = true;
    await pump(tester, [LibraryItem(book: sampleBook(), fileAvailable: true)]);
    await tester.scrollUntilVisible(find.text('Finished'), 200);

    await tester.tap(find.text('Finished'));
    await tester.pump();
    expect(find.text('The reading status could not be saved.'), findsOneWidget);
    expect(editor.statuses, isEmpty);
  });

  testWidgets('fits a small phone with large text when the file is there', (
    tester,
  ) async {
    useSmallPhoneWithLargeText(tester);
    await pump(tester, [
      LibraryItem(
        book: sampleBook(title: longTitle)
            .copyWith(readingStatus: ReadingStatus.reading),
        fileAvailable: true,
        progression: 0.34,
      ),
    ]);
    await tester.scrollUntilVisible(find.text('Remove from library'), 200);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    useSmallPhoneWithLargeText(tester);
    await pump(tester, [
      LibraryItem(book: sampleBook(title: longTitle), fileAvailable: false),
    ]);
    expect(find.text(longTitle), findsWidgets);
  });

  testWidgets('on a tablet the details keep to the readable width', (
    tester,
  ) async {
    useTablet(tester);
    await pump(tester, [
      LibraryItem(book: sampleBook(title: longTitle), fileAvailable: true),
    ]);
    expectReadableWidth(tester, find.text(longTitle));
  });

  testWidgets('fits a phone in landscape', (tester) async {
    useLandscapePhone(tester);
    await pump(tester, [
      LibraryItem(book: sampleBook(title: longTitle), fileAvailable: false),
    ]);
    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text(longTitle).first).dx,
      greaterThanOrEqualTo(landscapeCutout),
    );
  });
}
