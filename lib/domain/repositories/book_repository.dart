import '../entities/book.dart';
import '../entities/enums.dart';
import '../entities/managed_path.dart';

/// Library records (DATABASE_SCHEMA.md §8.3). Only touches the database:
/// moving or deleting publication files is the job of the storage workflows.
abstract interface class BookRepository {
  /// All books, most recently added first.
  Stream<List<Book>> watchBooks();

  Future<Book?> getBook(String bookId);

  /// Books whose file has [checksum]; used to warn about duplicate imports.
  Future<List<Book>> findBooksByChecksum(String checksum);

  /// Throws [DatabaseError] with `constraintViolation` if the ID or file path
  /// is already in use.
  Future<void> addBook(Book book);

  /// Replaces the descriptive metadata of an existing book. File, checksum,
  /// status and timestamps other than `updatedAt` are left unchanged.
  Future<void> updateBookMetadata(Book book);

  /// Sets the details the user can edit (title, authors, language) and
  /// stamps `updatedAt`; nothing else changes. [title] is trimmed and must
  /// not be empty; [authors] are trimmed and blank names dropped; a blank
  /// [language] is stored as null. Throws [ArgumentError] for an empty
  /// title and [DatabaseError] with `notFound` for an unknown book.
  Future<void> updateBookDetails(
    String bookId, {
    required String title,
    required List<String> authors,
    required String? language,
  });

  /// Points the book at [coverPath] (null for the drawn cover) and stamps
  /// `updatedAt`. Throws [DatabaseError] with `notFound` for an unknown
  /// book. The cover file itself is managed by the cover workflow.
  Future<void> updateCoverPath(String bookId, ManagedPath? coverPath);

  Future<void> updateReadingStatus(String bookId, ReadingStatus status);

  /// Sets how the book looks in the dark PDF theme. Leaves `updatedAt`
  /// alone: it is a reading setting. Throws [DatabaseError] with `notFound`
  /// for an unknown book.
  Future<void> updatePdfDarkStyle(String bookId, PdfDarkStyle style);

  /// Sets `lastOpenedAt` to [at] and moves an unread book to
  /// [ReadingStatus.reading]. Finished books stay finished.
  Future<void> recordOpened(String bookId, DateTime at);

  /// Deletes the record; progress, bookmarks, highlights and collection links
  /// are removed by cascade.
  Future<void> removeBook(String bookId);
}
