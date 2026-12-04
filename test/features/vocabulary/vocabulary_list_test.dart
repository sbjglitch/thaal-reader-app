import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/domain/entities/book.dart';
import 'package:thaal/domain/entities/dictionary_entry.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/features/bookmarks/application/bookmarks.dart';
import 'package:thaal/features/quotes/application/quotes.dart';
import 'package:thaal/features/saved/presentation/saved_screen.dart';
import 'package:thaal/features/vocabulary/application/vocabulary.dart';
import 'package:thaal/features/vocabulary/presentation/vocabulary_list.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/memory_vocabulary.dart';
import '../../support/screen_sizes.dart';
import '../bookmarks/fake_bookmarks.dart';

VocabularyWord _word(
  String id,
  String word, {
  String? bookId = 'book-1',
  String? bookTitle = 'Middlemarch',
  String? sentence = 'The joys were ephemeral.',
  int minute = 0,
}) {
  final at = fixedTime.add(Duration(minutes: minute));
  return VocabularyWord(
    id: id,
    word: word,
    meanings: const [
      WordMeaning(
        wordClass: WordClass.adjective,
        definition: 'lasting a very short time',
        synonyms: ['transient'],
      ),
      WordMeaning(wordClass: WordClass.noun, definition: 'a brief thing'),
    ],
    sentence: sentence,
    bookId: bookId,
    bookTitle: bookTitle,
    locator: bookId == null
        ? null
        : SerializedLocator.fromEnvelope(
            const LocatorEnvelope(
              format: PublicationFormat.epub,
              locator: {
                'href': 'c1',
                'progression': 0.42,
                'title': 'Chapter 1',
              },
            ),
          ),
    createdAt: at,
    updatedAt: at,
  );
}

void main() {
  late MemoryVocabularyRepository repository;
  setUp(() => repository = MemoryVocabularyRepository());

  Future<void> pump(
    WidgetTester tester, {
    Set<String> missingFiles = const {},
    Widget screen = const Scaffold(body: VocabularyList()),
  }) async {
    final books = <String, Book>{'book-1': sampleBook(title: 'Middlemarch')};
    const interpreter = HrefLocatorInterpreter();
    final router = GoRouter(
      initialLocation: '/saved',
      routes: [
        GoRoute(path: '/saved', builder: (_, _) => screen),
        GoRoute(
          path: '/reader/:bookId',
          builder: (_, state) => Text('reader ${state.uri}'),
        ),
        GoRoute(
          path: '/library/books/:bookId',
          builder: (_, state) => Text('details ${state.uri}'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vocabularyRepositoryProvider.overrideWithValue(repository),
          bookRepositoryProvider.overrideWithValue(LookupBooks(books.values)),
          allBookmarksProvider.overrideWith((ref) => Stream.value(const [])),
          allQuotesProvider.overrideWith((ref) => Stream.value(const [])),
          allVocabularyProvider.overrideWith(
            (ref) => repository.watchAllWords().map(
              (list) => [
                for (final word in list)
                  switch (books[word.bookId]) {
                    final book? => VocabularyEntry(
                      word: word,
                      book: book,
                      location: switch (word.locator?.decode(book.format)) {
                        final envelope? => interpreter.describe(envelope),
                        null => null,
                      },
                      fileAvailable: !missingFiles.contains(book.id),
                    ),
                    null => VocabularyEntry(word: word),
                  },
              ],
            ),
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(VocabularyTile).first);
    await tester.pumpAndSettle();
  }

  testWidgets('explains how to save a word when there are none', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('No words yet'), findsOneWidget);
    expect(find.textContaining('Look up'), findsOneWidget);
  });

  testWidgets('lists words newest first with a meaning and their source', (
    tester,
  ) async {
    repository.items.addAll([
      _word('a', 'ephemeral', minute: 1),
      _word('b', 'London', bookId: 'gone', bookTitle: 'Persuasion', minute: 5),
      _word('c', 'lucid', bookId: null, bookTitle: null, minute: 9),
    ]);
    await pump(tester);
    expect(
      tester
          .widgetList<VocabularyTile>(find.byType(VocabularyTile))
          .map((tile) => tile.entry.word.word),
      ['lucid', 'London', 'ephemeral'],
    );
    expect(find.text('lasting a very short time'), findsNWidgets(3));
    expect(
      find.textContaining('Middlemarch · Chapter 1 · 42%'),
      findsOneWidget,
    );
    expect(find.textContaining('Persuasion (removed) · '), findsOneWidget);
  });

  testWidgets('the list and a word\'s sheet meet the accessibility '
      'guidelines', (tester) async {
    repository.items.addAll([
      _word('a', 'ephemeral', minute: 1),
      _word('b', 'lucid', bookId: null, bookTitle: null, minute: 9),
    ]);
    await pump(tester);
    await expectAccessible(tester);
    await tester.tap(find.text('ephemeral'));
    await tester.pumpAndSettle();
    // The sentence is selectable.
    await expectAccessible(tester, tapTargetSize: false);
  });

  testWidgets('a word shows its sentence and all meanings, then opens in '
      'its book at its place', (tester) async {
    repository.items.add(_word('w-1', 'ephemeral'));
    await pump(tester);
    await openSheet(tester);
    expect(find.text('“The joys were ephemeral.”'), findsOneWidget);
    expect(find.text('adjective'), findsOneWidget);
    expect(find.text('a brief thing'), findsOneWidget);
    expect(find.text('Also: transient'), findsOneWidget);

    await tester.tap(find.text('Open in book'));
    await tester.pumpAndSettle();
    expect(find.text('reader /reader/book-1?word=w-1'), findsOneWidget);
  });

  testWidgets('a missing book file offers its details; a removed book '
      'offers nothing', (tester) async {
    repository.items.addAll([
      _word('w-1', 'ephemeral'),
      _word('w-2', 'London', bookId: 'gone', minute: 5),
    ]);
    await pump(tester, missingFiles: {'book-1'});
    await openSheet(tester);
    expect(find.text('Open in book'), findsNothing);
    expect(find.text('Book details'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
    Navigator.of(tester.element(find.text('Delete'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byType(VocabularyTile).last);
    await tester.pumpAndSettle();
    expect(find.text('Open in book'), findsNothing);
    await tester.tap(find.text('Book details'));
    await tester.pumpAndSettle();
    expect(find.text('details /library/books/book-1'), findsOneWidget);
  });

  testWidgets('delete offers undo', (tester) async {
    repository.items.add(_word('w-1', 'ephemeral'));
    await pump(tester);
    await openSheet(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repository.items, isEmpty);
    expect(find.text('Word deleted.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repository.items.single.word, 'ephemeral');
    expect(repository.items.single.bookId, 'book-1');
  });

  testWidgets('the Saved tab has a Vocabulary section', (tester) async {
    repository.items.add(_word('w-1', 'ephemeral'));
    await pump(tester, screen: const SavedScreen());
    await tester.tap(find.widgetWithText(Tab, 'Vocabulary'));
    await tester.pumpAndSettle();
    expect(find.text('ephemeral'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    useSmallPhoneWithLargeText(tester);
    repository.items.add(
      _word('w-1', 'antidisestablishmentarianism', bookTitle: longTitle),
    );
    await pump(tester, screen: const SavedScreen());
    await tester.tap(find.widgetWithText(Tab, 'Vocabulary'));
    await tester.pumpAndSettle();
    await openSheet(tester);
  });

  testWidgets('on a tablet the list keeps to the readable width', (
    tester,
  ) async {
    useTablet(tester);
    repository.items.add(_word('w-1', 'ephemeral', bookTitle: longTitle));
    await pump(tester, screen: const SavedScreen());
    await tester.tap(find.widgetWithText(Tab, 'Vocabulary'));
    await tester.pumpAndSettle();
    expectReadableWidth(tester, find.byType(VocabularyTile));
  });
}
