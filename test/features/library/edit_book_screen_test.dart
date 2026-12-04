import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/domain/entities/book.dart';
import 'package:thaal/domain/repositories/book_repository.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/library/presentation/edit_book_screen.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/screen_sizes.dart';

typedef _Saved = ({String title, List<String> authors, String? language});

class _FakeBooks implements BookRepository {
  final saved = <_Saved>[];
  bool fail = false;

  @override
  Future<void> updateBookDetails(
    String bookId, {
    required String title,
    required List<String> authors,
    required String? language,
  }) async {
    if (fail) throw StateError('fake');
    saved.add((title: title, authors: authors, language: language));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeBooks books;

  setUp(() => books = _FakeBooks());

  Book book({String? language = 'en-US'}) {
    final base = sampleBook();
    return Book(
      id: base.id,
      title: base.title,
      authors: base.authors,
      language: language,
      format: base.format,
      filePath: base.filePath,
      fileSizeBytes: base.fileSizeBytes,
      fileChecksum: base.fileChecksum,
      addedAt: base.addedAt,
      updatedAt: base.updatedAt,
    );
  }

  /// Opens the edit screen from a home page, so saving and leaving pop.
  Future<void> pump(WidgetTester tester, {Book? edited}) async {
    final item = LibraryItem(book: edited ?? book(), fileAvailable: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryItemsProvider.overrideWith((ref) => Stream.value([item])),
          bookRepositoryProvider.overrideWithValue(books),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const EditBookScreen(bookId: 'book-1'),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  TextButton saveButton(WidgetTester tester) =>
      tester.widget<TextButton>(find.widgetWithText(TextButton, 'Save'));

  testWidgets('shows the current details; Save waits for a change', (
    tester,
  ) async {
    await pump(tester);

    expect(find.widgetWithText(TextField, 'Sample Book'), findsOneWidget);
    // Text fields take a long press.
    await expectAccessible(tester, tapTargetSize: false);
    expect(find.widgetWithText(TextField, 'A. Author'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'B. Author'), findsOneWidget);
    expect(find.text('English (en-US)'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Sample Book'), 'X');
    await tester.pump();
    expect(saveButton(tester).onPressed, isNotNull);
  });

  testWidgets('an empty title cannot be saved', (tester) async {
    await pump(tester);

    await tester.enterText(find.widgetWithText(TextField, 'Sample Book'), '  ');
    await tester.pump();
    expect(find.text('Enter a title'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);
  });

  testWidgets('saves the edited details and closes', (tester) async {
    await pump(tester);

    await tester.enterText(
      find.widgetWithText(TextField, 'Sample Book'),
      ' New title ',
    );
    await tester.tap(find.byTooltip('Remove author 1'));
    await tester.pump();
    await tester.tap(find.text('Add author'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'C. Writer');
    await tester.pump();

    // Language: search, then pick.
    await tester.tap(find.text('English (en-US)'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search languages'),
      'മലയ',
    );
    await tester.pump();
    await tester.tap(find.text('Malayalam'));
    await tester.pumpAndSettle();
    expect(find.text('Malayalam'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final saved = books.saved.single;
    expect(saved.title, ' New title ');
    expect(saved.authors, ['B. Author', 'C. Writer']);
    expect(saved.language, 'ml');
    expect(find.text('Book updated.'), findsOneWidget);
    expect(find.byType(EditBookScreen), findsNothing);
  });

  testWidgets('choosing the same language keeps its specific tag', (
    tester,
  ) async {
    await pump(tester);

    await tester.tap(find.text('English (en-US)'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search languages'),
      'english',
    );
    await tester.pump();
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'English'))
          .selected,
      isTrue,
    );
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    // Nothing changed, so there is nothing to save.
    expect(find.text('English (en-US)'), findsOneWidget);
    expect(saveButton(tester).onPressed, isNull);

    await tester.tap(find.text('English (en-US)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not set'));
    await tester.pumpAndSettle();
    expect(find.text('Not set'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(books.saved.single.language, isNull);
  });

  testWidgets('the current language is listed first, once', (tester) async {
    await pump(tester);
    await tester.tap(find.text('English (en-US)'));
    await tester.pumpAndSettle();

    final english = find.widgetWithText(ListTile, 'English');
    expect(english, findsOneWidget);
    expect(tester.widget<ListTile>(english).selected, isTrue);
    expect(
      tester.getTopLeft(english).dy,
      lessThan(tester.getTopLeft(find.text('Afrikaans')).dy),
    );
  });

  testWidgets('an unlisted language from the book stays choosable', (
    tester,
  ) async {
    await pump(tester, edited: book(language: 'tok'));

    expect(find.text('tok'), findsOneWidget);
    await tester.tap(find.text('tok'));
    await tester.pumpAndSettle();
    expect(find.text('From the book'), findsOneWidget);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Sample Book'), 'X');
    await tester.pump();

    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(EditBookScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(EditBookScreen), findsNothing);
    expect(books.saved, isEmpty);
  });

  testWidgets('leaving without changes does not ask', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(EditBookScreen), findsNothing);
  });

  testWidgets('a failed save keeps the edits and says so', (tester) async {
    books.fail = true;
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Sample Book'), 'X');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('Your changes could not be saved. Try again.'),
      findsOneWidget,
    );
    expect(find.byType(EditBookScreen), findsOneWidget);
    expect(find.widgetWithText(TextField, 'X'), findsOneWidget);
  });

  testWidgets('an unknown book shows a recoverable state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryItemsProvider.overrideWith((ref) => Stream.value(const [])),
          bookRepositoryProvider.overrideWithValue(books),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const EditBookScreen(bookId: 'book-1'),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Book not found'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    useSmallPhoneWithLargeText(tester);
    await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Add author'), findsOneWidget);
  });

  testWidgets('on a tablet the form keeps to the readable width', (
    tester,
  ) async {
    useTablet(tester);
    await pump(tester);
    expectReadableWidth(tester, find.byType(TextField));
  });
}
