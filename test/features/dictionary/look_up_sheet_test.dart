import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/dictionary_entry.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/domain/services/dictionary.dart';
import 'package:thaal/features/dictionary/presentation/look_up_sheet.dart';
import 'package:thaal/features/vocabulary/application/vocabulary.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';
import '../../support/memory_vocabulary.dart';

class _FakeDictionary implements Dictionary {
  final Map<String, List<DictionaryEntry>> entries = {};
  final List<String> asked = [];
  bool unavailable = false;

  @override
  Future<List<DictionaryEntry>> lookUp(String key) async {
    asked.add(key);
    if (unavailable) throw const DictionaryUnavailable('test');
    return entries[key] ?? const [];
  }
}

const _ephemeral = DictionaryEntry(
  headword: 'ephemeral',
  meanings: [
    WordMeaning(
      wordClass: WordClass.adjective,
      definition: 'lasting a very short time',
      example: 'the ephemeral joys of childhood',
      synonyms: ['transient', 'short-lived'],
    ),
    WordMeaning(wordClass: WordClass.noun, definition: 'anything short-lived'),
    WordMeaning(
      wordClass: WordClass.adjective,
      definition: 'living a single day',
    ),
  ],
);

void main() {
  late _FakeDictionary dictionary;
  late MemoryVocabularyRepository vocabulary;
  setUp(() {
    dictionary = _FakeDictionary();
    vocabulary = MemoryVocabularyRepository();
  });

  Future<void> pump(
    WidgetTester tester,
    String selection, {
    VocabularySource? source,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dictionaryProvider.overrideWithValue(dictionary),
          vocabularyRepositoryProvider.overrideWithValue(vocabulary),
          bookRepositoryProvider.overrideWithValue(
            LookupBooks([sampleBook(title: 'Pride')]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: LookUpSheet(selection: selection, source: source),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('meets the accessibility guidelines', (tester) async {
    dictionary.entries['ephemeral'] = [_ephemeral];
    await pump(
      tester,
      'ephemeral',
      source: const VocabularySource(
        bookId: 'book-1',
        locator: LocatorEnvelope(
          format: PublicationFormat.epub,
          locator: {'href': 'c1'},
        ),
        sentence: 'Joys are ephemeral.',
      ),
    );
    await expectAccessible(tester);
  });

  testWidgets('a word is saved to the vocabulary with its sentence, and '
      'removed again', (tester) async {
    dictionary.entries['ephemeral'] = [_ephemeral];
    await pump(
      tester,
      'ephemeral',
      source: const VocabularySource(
        bookId: 'book-1',
        locator: LocatorEnvelope(
          format: PublicationFormat.epub,
          locator: {'href': 'c1'},
        ),
        sentence: 'Joys are ephemeral.',
      ),
    );
    await tester.tap(find.byTooltip('Save to vocabulary'));
    await tester.pumpAndSettle();
    final saved = vocabulary.items.single;
    expect(saved.word, 'ephemeral');
    expect(saved.meanings, hasLength(3));
    expect(saved.sentence, 'Joys are ephemeral.');
    expect(saved.bookTitle, 'Pride');
    expect(find.byTooltip('Remove from vocabulary'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove from vocabulary'));
    await tester.pumpAndSettle();
    expect(vocabulary.items, isEmpty);
    expect(find.byTooltip('Save to vocabulary'), findsOneWidget);
  });

  testWidgets('a word already saved shows as saved; each entry has its own '
      'button', (tester) async {
    dictionary.entries['turning'] = [
      const DictionaryEntry(
        headword: 'turning',
        meanings: [
          WordMeaning(wordClass: WordClass.noun, definition: 'a bend'),
        ],
      ),
      const DictionaryEntry(
        headword: 'turn',
        meanings: [
          WordMeaning(wordClass: WordClass.verb, definition: 'change course'),
        ],
      ),
    ];
    await vocabulary.addWord(
      VocabularyWord(
        id: 'w',
        word: 'Turn',
        meanings: const [],
        createdAt: fixedTime,
        updatedAt: fixedTime,
      ),
    );
    await pump(tester, 'turning');
    expect(find.byTooltip('Remove from vocabulary'), findsOneWidget);
    expect(find.byTooltip('Save to vocabulary'), findsOneWidget);
    await tester.tap(find.byTooltip('Save to vocabulary'));
    await tester.pumpAndSettle();
    expect(vocabulary.items.map((w) => w.word), ['Turn', 'turning']);
    expect(vocabulary.items.last.bookId, isNull);
  });

  testWidgets('a failed save is shown on the button and can be retried', (
    tester,
  ) async {
    dictionary.entries['ephemeral'] = [_ephemeral];
    await pump(tester, 'ephemeral');
    vocabulary.failNext = const DatabaseError(
      DatabaseErrorKind.failure,
      'test',
    );
    await tester.tap(find.byTooltip('Save to vocabulary'));
    await tester.pumpAndSettle();
    expect(vocabulary.items, isEmpty);
    final retry = find.byTooltip(
      'The vocabulary could not be changed. Try again',
    );
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(vocabulary.items, hasLength(1));
    expect(find.byTooltip('Remove from vocabulary'), findsOneWidget);
  });

  testWidgets('shows meanings grouped by word class, with examples and '
      'synonyms', (tester) async {
    dictionary.entries['ephemeral'] = [_ephemeral];
    await pump(tester, ' “Ephemeral,” ');
    expect(dictionary.asked, ['ephemeral']);
    expect(find.text('ephemeral'), findsOneWidget);
    // Both adjective meanings sit under one label, numbered.
    expect(find.text('adjective'), findsOneWidget);
    expect(find.text('noun'), findsOneWidget);
    expect(find.text('living a single day'), findsOneWidget);
    expect(find.text('“the ephemeral joys of childhood”'), findsOneWidget);
    expect(find.text('Also: transient, short-lived'), findsOneWidget);
    expect(find.text('From Open English WordNet'), findsOneWidget);
    final adjectiveTop = tester.getTopLeft(find.text('adjective')).dy;
    final nounTop = tester.getTopLeft(find.text('noun')).dy;
    expect(
      tester.getTopLeft(find.text('living a single day')).dy,
      inInclusiveRange(adjectiveTop, nounTop),
    );
  });

  testWidgets('a word that is not in the dictionary says so', (tester) async {
    await pump(tester, 'zzyzx');
    expect(find.text('No definition found'), findsOneWidget);
    expect(find.textContaining('“zzyzx”'), findsOneWidget);
  });

  testWidgets('a long selection asks for a word', (tester) async {
    await pump(tester, 'one two three four five six');
    expect(find.text('Select a word'), findsOneWidget);
    expect(dictionary.asked, isEmpty);
  });

  testWidgets('an unavailable dictionary can be tried again', (tester) async {
    dictionary
      ..unavailable = true
      ..entries['ephemeral'] = [_ephemeral];
    await pump(tester, 'ephemeral');
    expect(find.text('The dictionary could not be opened'), findsOneWidget);

    dictionary.unavailable = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('lasting a very short time'), findsOneWidget);
  });

  testWidgets('fits a small phone with large text', (tester) async {
    useSmallPhoneWithLargeText(tester);
    dictionary.entries['ephemeral'] = [_ephemeral];
    await pump(tester, 'ephemeral');
    await pump(tester, 'zzyzx');
  });
}
