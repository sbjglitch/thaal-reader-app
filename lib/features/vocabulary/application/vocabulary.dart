import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/utils/clock.dart';
import '../../../core/utils/uuid.dart';
import '../../../domain/entities/book.dart';
import '../../../domain/entities/dictionary_entry.dart';
import '../../../domain/entities/locator_envelope.dart';
import '../../../domain/entities/reading_data.dart';
import '../../../domain/repositories/book_repository.dart';
import '../../../domain/repositories/vocabulary_repository.dart';
import '../../../services/reader/publication_reader.dart';
import '../../library/application/library_items.dart';

/// Where a looked-up word was found: its book, its place, and the sentence
/// around it (private reading content: never log it).
final class VocabularySource {
  const VocabularySource({
    required this.bookId,
    required this.locator,
    this.sentence,
  });

  final String bookId;
  final LocatorEnvelope locator;
  final String? sentence;
}

/// A saved word ready to show. [book] is null once its book is removed
/// (the word keeps the title it had); [location] is null when there is no
/// place or the stored one cannot be decoded.
final class VocabularyEntry {
  const VocabularyEntry({
    required this.word,
    this.book,
    this.location,
    this.fileAvailable = false,
  });

  final VocabularyWord word;
  final Book? book;
  final ReaderPosition? location;

  /// Whether the book's file is present, so the book can be opened.
  final bool fileAvailable;

  /// Whether the book can be opened: at the word's place, or at the saved
  /// reading position when the place cannot be read.
  bool get canOpen => book != null && fileAvailable;
}

/// All saved words, newest first, for the Saved tab.
final allVocabularyProvider = StreamProvider.autoDispose<List<VocabularyEntry>>(
  (ref) async* {
    final interpreter = ref.watch(locatorInterpreterProvider);
    final items = {
      for (final item in await ref.watch(libraryItemsProvider.future))
        item.book.id: item,
    };
    yield* ref
        .watch(vocabularyRepositoryProvider)
        .watchAllWords()
        .map(
          (list) => [
            for (final word in list)
              switch (items[word.bookId]) {
                final item? => VocabularyEntry(
                  word: word,
                  book: item.book,
                  location: switch (word.locator?.decode(item.book.format)) {
                    final envelope? => interpreter.describe(envelope),
                    null => null,
                  },
                  fileAvailable: item.fileAvailable,
                ),
                null => VocabularyEntry(word: word),
              },
          ],
        );
  },
);

/// The saved word with this `vocabularyKey`, or null; updates as words are
/// saved and deleted.
final savedWordProvider = StreamProvider.autoDispose
    .family<VocabularyWord?, String>(
      (ref, key) => ref.watch(vocabularyRepositoryProvider).watchWordByKey(key),
    );

/// Saves, deletes and restores words. Errors propagate as `AppError`;
/// callers report them and show nothing as saved.
class VocabularyActions {
  VocabularyActions(
    this._words,
    this._books, {
    this._clock = DateTime.now,
    this._newId = generateUuidV4,
  });

  final VocabularyRepository _words;
  final BookRepository _books;
  final Clock _clock;
  final String Function() _newId;

  /// Saves [entry]'s headword with all its meanings, found at [source]
  /// when given; the book's title is copied so the word can still say
  /// where it came from after the book is removed. Throws `DatabaseError`
  /// `constraintViolation` when the word is already saved.
  Future<VocabularyWord> add(
    DictionaryEntry entry, {
    VocabularySource? source,
  }) async {
    final book = source == null ? null : await _books.getBook(source.bookId);
    final now = _clock();
    final word = VocabularyWord(
      id: _newId(),
      word: entry.headword,
      meanings: entry.meanings,
      sentence: source?.sentence,
      bookId: book?.id,
      bookTitle: book?.title,
      locator: book == null
          ? null
          : SerializedLocator.fromEnvelope(source!.locator),
      createdAt: now,
      updatedAt: now,
    );
    await _words.addWord(word);
    return word;
  }

  Future<void> delete(VocabularyWord word) => _words.deleteWord(word.id);

  /// Puts back a just-deleted word (undo). Its book may have been removed
  /// meanwhile; it is then kept without it.
  Future<void> restore(VocabularyWord word) async {
    final bookId = word.bookId;
    final bookExists = bookId == null || await _books.getBook(bookId) != null;
    await _words.addWord(
      bookExists
          ? word
          : VocabularyWord(
              id: word.id,
              word: word.word,
              meanings: word.meanings,
              sentence: word.sentence,
              bookTitle: word.bookTitle,
              createdAt: word.createdAt,
              updatedAt: word.updatedAt,
            ),
    );
  }
}

final vocabularyActionsProvider = Provider<VocabularyActions>(
  (ref) => VocabularyActions(
    ref.watch(vocabularyRepositoryProvider),
    ref.watch(bookRepositoryProvider),
  ),
);
