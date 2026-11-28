import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../domain/repositories/book_repository.dart';

/// Saves the details a user can edit on a book (title, authors, language).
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
}

final bookEditorProvider = Provider<BookEditor>(
  (ref) => BookEditor(ref.watch(bookRepositoryProvider)),
);
