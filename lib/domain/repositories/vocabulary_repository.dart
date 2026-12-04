import '../entities/reading_data.dart';

abstract interface class VocabularyRepository {
  /// Every saved word, newest first.
  Stream<List<VocabularyWord>> watchAllWords();

  /// The saved word whose [VocabularyWord.key] is [key], or null; updates
  /// as it is saved or deleted.
  Stream<VocabularyWord?> watchWordByKey(String key);

  Future<VocabularyWord?> getWord(String wordId);

  /// Throws `DatabaseError` `constraintViolation` when the word is already
  /// saved.
  Future<void> addWord(VocabularyWord word);

  Future<void> deleteWord(String wordId);
}
