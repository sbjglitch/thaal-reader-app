import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/dictionary_entry.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/locator_envelope.dart';
import 'package:thaal/features/vocabulary/application/vocabulary.dart';

import '../../support/fixtures.dart';
import '../../support/memory_vocabulary.dart';

const _entry = DictionaryEntry(
  headword: 'Ephemeral',
  meanings: [
    WordMeaning(wordClass: WordClass.adjective, definition: 'short-lived'),
    WordMeaning(wordClass: WordClass.noun, definition: 'a brief thing'),
  ],
);

const _source = VocabularySource(
  bookId: 'book-1',
  locator: LocatorEnvelope(
    format: PublicationFormat.epub,
    locator: {'href': 'c3'},
  ),
  sentence: 'Joys are ephemeral.',
);

void main() {
  late MemoryVocabularyRepository repository;
  late LookupBooks books;
  late VocabularyActions actions;
  var ids = 0;

  setUp(() {
    repository = MemoryVocabularyRepository();
    books = LookupBooks([sampleBook(title: 'Pride')]);
    actions = VocabularyActions(
      repository,
      books,
      clock: () => fixedTime,
      newId: () => 'w-${ids++}',
    );
  });

  test(
    'saves the word with all its meanings, sentence, book and place',
    () async {
      final word = await actions.add(_entry, source: _source);
      expect(repository.items.single, same(word));
      expect(word.word, 'Ephemeral');
      expect(word.key, 'ephemeral');
      expect(word.meanings.map((m) => m.definition), [
        'short-lived',
        'a brief thing',
      ]);
      expect(word.sentence, 'Joys are ephemeral.');
      expect(word.bookId, 'book-1');
      expect(word.bookTitle, 'Pride');
      expect(
        word.locator?.decode(PublicationFormat.epub)?.locator['href'],
        'c3',
      );
      expect(word.createdAt, fixedTime);
    },
  );

  test(
    'saves without a place when there is none or its book is gone',
    () async {
      final plain = await actions.add(_entry);
      expect(plain.bookId, isNull);
      expect(plain.sentence, isNull);
      await actions.delete(plain);

      books.books.clear();
      final orphan = await actions.add(_entry, source: _source);
      expect(orphan.bookId, isNull);
      expect(orphan.bookTitle, isNull);
      expect(orphan.locator, isNull);
      expect(orphan.sentence, 'Joys are ephemeral.');
    },
  );

  test('a word already saved is refused', () async {
    await actions.add(_entry);
    await expectLater(
      actions.add(const DictionaryEntry(headword: 'ephemeral', meanings: [])),
      throwsA(isA<DatabaseError>()),
    );
    expect(repository.items, hasLength(1));
  });

  test(
    'delete and restore; restored without a book removed meanwhile',
    () async {
      final word = await actions.add(_entry, source: _source);
      await actions.delete(word);
      expect(repository.items, isEmpty);
      await actions.restore(word);
      expect(repository.items.single.bookId, 'book-1');

      await actions.delete(word);
      books.books.clear();
      await actions.restore(word);
      final restored = repository.items.single;
      expect(restored.id, word.id);
      expect(restored.bookId, isNull);
      expect(restored.locator, isNull);
      expect(restored.bookTitle, 'Pride');
      expect(restored.sentence, 'Joys are ephemeral.');
    },
  );
}
