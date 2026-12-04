import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/domain/entities/book.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/domain/repositories/quote_repository.dart';
import 'package:thaal/features/bookmarks/application/bookmarks.dart';
import 'package:thaal/features/quotes/application/quotes.dart';
import 'package:thaal/features/quotes/presentation/quotes_list.dart';
import 'package:thaal/features/saved/presentation/saved_screen.dart';
import 'package:thaal/features/vocabulary/application/vocabulary.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/screen_sizes.dart';
import '../bookmarks/fake_bookmarks.dart';

/// In-memory [QuoteRepository] that re-emits after every change.
class MemoryQuoteRepository implements QuoteRepository {
  final List<Quote> items = [];
  final _changes = StreamController<void>.broadcast();

  @override
  Stream<List<Quote>> watchAllQuotes() async* {
    List<Quote> sorted() =>
        [...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    yield sorted();
    yield* _changes.stream.map((_) => sorted());
  }

  @override
  Future<Quote?> getQuote(String quoteId) async =>
      items.where((q) => q.id == quoteId).firstOrNull;

  @override
  Future<void> addQuote(Quote quote) async {
    items.add(quote);
    _changes.add(null);
  }

  @override
  Future<void> deleteQuote(String quoteId) async {
    items.removeWhere((q) => q.id == quoteId);
    _changes.add(null);
  }
}

Quote _quote(
  String id, {
  String bookId = 'book-1',
  String text = 'It is a truth universally acknowledged.',
  int minute = 0,
}) {
  final at = fixedTime.add(Duration(minutes: minute));
  return Quote(
    id: id,
    bookId: bookId,
    text: text,
    locator: SerializedLocator.fromEnvelope(
      const LocatorEnvelope(
        format: PublicationFormat.epub,
        locator: {'href': 'c1', 'progression': 0.42, 'title': 'Chapter 1'},
      ),
    ),
    createdAt: at,
    updatedAt: at,
  );
}

void main() {
  late MemoryQuoteRepository repository;
  setUp(() => repository = MemoryQuoteRepository());

  Future<void> pump(
    WidgetTester tester, {
    Set<String> missingFiles = const {},
    Widget screen = const Scaffold(body: QuotesList()),
  }) async {
    final books = <String, Book>{
      'book-1': sampleBook(title: 'Middlemarch'),
      'book-2': sampleBook(id: 'book-2', title: 'Persuasion'),
    };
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
          quoteRepositoryProvider.overrideWithValue(repository),
          allBookmarksProvider.overrideWith((ref) => Stream.value(const [])),
          allVocabularyProvider.overrideWith((ref) => Stream.value(const [])),
          allQuotesProvider.overrideWith(
            (ref) => repository.watchAllQuotes().map(
              (list) => [
                for (final quote in list)
                  if (books[quote.bookId] case final book?)
                    QuoteEntry(
                      quote: quote,
                      book: book,
                      location: switch (quote.locator.decode(book.format)) {
                        final envelope? => interpreter.describe(envelope),
                        null => null,
                      },
                      fileAvailable: !missingFiles.contains(book.id),
                    ),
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
    await tester.tap(find.byType(QuoteTile).first);
    await tester.pumpAndSettle();
  }

  testWidgets('explains how to save a quote when there are none', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('No quotes yet'), findsOneWidget);
    expect(find.textContaining('Save quote'), findsOneWidget);
  });

  testWidgets('lists quotes newest first with where they came from', (
    tester,
  ) async {
    repository.items.addAll([
      _quote('old', text: 'Old line.', minute: 1),
      _quote('new', bookId: 'book-2', text: 'New line.', minute: 9),
    ]);
    await pump(tester);
    final texts = tester
        .widgetList<QuoteTile>(find.byType(QuoteTile))
        .map((tile) => tile.entry.quote.text);
    expect(texts, ['New line.', 'Old line.']);
    expect(find.textContaining('Persuasion · Chapter 1 · 42%'), findsOneWidget);
    expect(
      find.textContaining('Middlemarch · Chapter 1 · 42%'),
      findsOneWidget,
    );
  });

  testWidgets('the list and a quote\'s sheet meet the accessibility '
      'guidelines', (tester) async {
    repository.items.addAll([
      _quote('old', text: 'Old line.', minute: 1),
      _quote('new', bookId: 'book-2', text: 'New line.', minute: 9),
    ]);
    await pump(tester);
    await expectAccessible(tester);
    await openSheet(tester);
    await expectAccessible(tester);
  });

  testWidgets('a quote opens whole, then in its book at its place', (
    tester,
  ) async {
    repository.items.add(_quote('q-1', text: 'A ${'long ' * 200}quote.'));
    await pump(tester);
    await openSheet(tester);
    expect(find.byType(SelectableText), findsOneWidget);

    await tester.tap(find.text('Open in book'));
    await tester.pumpAndSettle();
    expect(find.text('reader /reader/book-1?quote=q-1'), findsOneWidget);
  });

  testWidgets('a quote in a missing book file offers its details', (
    tester,
  ) async {
    repository.items.add(_quote('q-1'));
    await pump(tester, missingFiles: {'book-1'});
    await openSheet(tester);
    expect(find.text('Open in book'), findsNothing);
    await tester.tap(find.text('Book details'));
    await tester.pumpAndSettle();
    expect(find.text('details /library/books/book-1'), findsOneWidget);
  });

  testWidgets('copy puts the quote on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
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
    repository.items.add(_quote('q-1', text: 'Copy me.'));
    await pump(tester);
    await openSheet(tester);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 'Copy me.');
    expect(find.text('Quote copied.'), findsOneWidget);
  });

  testWidgets('delete offers undo', (tester) async {
    repository.items.add(_quote('q-1', text: 'Keep me.'));
    await pump(tester);
    await openSheet(tester);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repository.items, isEmpty);
    expect(find.text('Quote deleted.'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(repository.items.single.text, 'Keep me.');
    expect(find.text('Keep me.'), findsOneWidget);
  });

  testWidgets('the Saved tab has Bookmarks and Quotes sections', (
    tester,
  ) async {
    repository.items.add(_quote('q-1', text: 'Saved line.'));
    await pump(tester, screen: const SavedScreen());
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('No bookmarks yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(Tab, 'Quotes'));
    await tester.pumpAndSettle();
    expect(find.text('Saved line.'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    useSmallPhoneWithLargeText(tester);
    repository.items.add(_quote('q-1', text: longTitle));
    await pump(tester, screen: const SavedScreen());
    await tester.tap(find.widgetWithText(Tab, 'Quotes'));
    await tester.pumpAndSettle();
    await openSheet(tester);
  });

  testWidgets('on a tablet the list keeps to the readable width', (
    tester,
  ) async {
    useTablet(tester);
    repository.items.add(_quote('q-1', text: longTitle));
    await pump(tester, screen: const SavedScreen());
    await tester.tap(find.widgetWithText(Tab, 'Quotes'));
    await tester.pumpAndSettle();
    expectReadableWidth(tester, find.byType(QuoteTile));
  });
}
