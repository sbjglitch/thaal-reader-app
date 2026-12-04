import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/repositories/book_repository.dart';

/// Saves what a user can change on a book: its details (title, authors,
/// language) and its reading status.
class BookEditor {
  const BookEditor(this._books);

  final BookRepository _books;

  /// See [BookRepository.updateBookDetails] for how values are cleaned.
  Future<void> save(
    String bookId, {
    required String title,
    required List<String> authors,
    required String? language,
  }) => _books.updateBookDetails(
    bookId,
    title: title,
    authors: authors,
    language: language,
  );

  /// Sets the reading status by hand (PRD FR-READ-04). The reading
  /// position is kept, so marking a book "Not started" loses nothing.
  Future<void> setReadingStatus(String bookId, ReadingStatus status) =>
      _books.updateReadingStatus(bookId, status);
}

final bookEditorProvider = Provider<BookEditor>(
  (ref) => BookEditor(ref.watch(bookRepositoryProvider)),
);
