import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/entities/dictionary_entry.dart';
import '../../domain/entities/locator_envelope.dart';
import '../../domain/entities/reading_data.dart';
import '../../domain/repositories/vocabulary_repository.dart';
import '../database/app_database.dart';
import 'database_support.dart';

class DriftVocabularyRepository implements VocabularyRepository {
  DriftVocabularyRepository(this._db);

  final AppDatabase _db;

  @override
  Stream<List<VocabularyWord>> watchAllWords() {
    final query = _db.select(_db.vocabularyWords)
      ..orderBy([
        (t) => OrderingTerm.desc(t.createdAt),
        (t) => OrderingTerm.asc(t.id),
      ]);
    return query.watch().map(
      (rows) => rows.map(vocabularyWordFromRow).toList(),
    );
  }

  @override
  Stream<VocabularyWord?> watchWordByKey(String key) {
    final query = _db.select(_db.vocabularyWords)
      ..where((t) => t.wordKey.equals(key));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : vocabularyWordFromRow(row),
    );
  }

  @override
  Future<VocabularyWord?> getWord(String wordId) =>
      guardDatabase('getWord', () {
        final query = _db.select(_db.vocabularyWords)
          ..where((t) => t.id.equals(wordId));
        return query.map(vocabularyWordFromRow).getSingleOrNull();
      });

  @override
  Future<void> addWord(VocabularyWord word) => guardDatabase('addWord', () {
    return _db
        .into(_db.vocabularyWords)
        .insert(
          VocabularyWordsCompanion.insert(
            id: word.id,
            word: word.word,
            wordKey: word.key,
            meaningsJson: encodeWordMeanings(word.meanings),
            sentence: Value(word.sentence),
            bookId: Value(word.bookId),
            bookTitle: Value(word.bookTitle),
            locatorJson: Value(word.locator?.json),
            createdAt: toEpochMillis(word.createdAt),
            updatedAt: toEpochMillis(word.updatedAt),
          ),
        );
  });

  @override
  Future<void> deleteWord(String wordId) => guardDatabase('deleteWord', () {
    return (_db.delete(
      _db.vocabularyWords,
    )..where((t) => t.id.equals(wordId))).go();
  });
}

/// Maps a stored row to the domain entity. Visible for the data layer.
VocabularyWord vocabularyWordFromRow(VocabularyWordRow row) => VocabularyWord(
  id: row.id,
  word: row.word,
  meanings: decodeWordMeanings(row.meaningsJson),
  sentence: row.sentence,
  bookId: row.bookId,
  bookTitle: row.bookTitle,
  locator: switch (row.locatorJson) {
    final json? => SerializedLocator.stored(json),
    null => null,
  },
  createdAt: fromEpochMillis(row.createdAt),
  updatedAt: fromEpochMillis(row.updatedAt),
);

/// The `meanings_json` array (DATABASE_SCHEMA.md §5.8): one object per
/// meaning with `class` (noun, verb, adjective, adverb), `definition`, and
/// optionally `example` and `synonyms`.
String encodeWordMeanings(List<WordMeaning> meanings) => jsonEncode([
  for (final meaning in meanings)
    {
      'class': meaning.wordClass.name,
      'definition': meaning.definition,
      'example': ?meaning.example,
      if (meaning.synonyms.isNotEmpty) 'synonyms': meaning.synonyms,
    },
]);

/// Reads [encodeWordMeanings]' array, leaving out meanings it cannot
/// understand (an unknown word class, no definition) rather than failing:
/// the word is still listed.
List<WordMeaning> decodeWordMeanings(String json) {
  final Object? decoded;
  try {
    decoded = jsonDecode(json);
  } on FormatException {
    return const [];
  }
  if (decoded is! List) return const [];
  return [
    for (final item in decoded)
      if (item case {
        'class': final String name,
        'definition': final String definition,
      })
        if (WordClass.values.asNameMap()[name] case final wordClass?)
          WordMeaning(
            wordClass: wordClass,
            definition: definition,
            example: switch (item['example']) {
              final String example => example,
              _ => null,
            },
            synonyms: switch (item['synonyms']) {
              final List<Object?> list => list.whereType<String>().toList(),
              _ => const [],
            },
          ),
  ];
}
