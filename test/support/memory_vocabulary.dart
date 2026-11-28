import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/book.dart';
import 'package:thaal/domain/entities/reading_data.dart';
import 'package:thaal/domain/repositories/book_repository.dart';
import 'package:thaal/domain/repositories/vocabulary_repository.dart';

/// Saved words in memory, refusing a second word with the same key as the
/// database does.
class MemoryVocabularyRepository implements VocabularyRepository {
  final List<VocabularyWord> items = [];
  final _changes = StreamController<void>.broadcast();

  /// When set, the next change throws this.
  AppError? failNext;

  List<VocabularyWord> _sorted() =>
      [...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  @override
  Stream<List<VocabularyWord>> watchAllWords() async* {
    yield _sorted();
    yield* _changes.stream.map((_) => _sorted());
  }

  @override
  Stream<VocabularyWord?> watchWordByKey(String key) async* {
    VocabularyWord? find() => items.where((w) => w.key == key).firstOrNull;
    yield find();
    yield* _changes.stream.map((_) => find());
  }

  @override
  Future<VocabularyWord?> getWord(String wordId) async =>
      items.where((w) => w.id == wordId).firstOrNull;

  void _maybeFail() {
    final failure = failNext;
    failNext = null;
    if (failure != null) throw failure;
  }

  @override
  Future<void> addWord(VocabularyWord word) async {
    _maybeFail();
    if (items.any((w) => w.key == word.key || w.id == word.id)) {
      throw const DatabaseError(
        DatabaseErrorKind.constraintViolation,
        'duplicate',
      );
    }
    items.add(word);
    _changes.add(null);
  }

  @override
  Future<void> deleteWord(String wordId) async {
    _maybeFail();
    items.removeWhere((w) => w.id == wordId);
    _changes.add(null);
  }
}

/// Books found by id; nothing else is supported.
class LookupBooks extends Fake implements BookRepository {
  LookupBooks([Iterable<Book> books = const []])
    : books = {for (final book in books) book.id: book};

  final Map<String, Book> books;

  @override
  Future<Book?> getBook(String bookId) async => books[bookId];
}
