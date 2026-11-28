import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/errors/app_errors.dart';
import '../../core/logging/app_logger.dart';
import '../../domain/entities/book.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/managed_path.dart';
import '../../domain/repositories/book_repository.dart';
import '../../domain/services/cover_image_processor.dart';
import '../../domain/services/pdf_page_renderer.dart';
import '../../domain/services/publication_inspector.dart';
import '../storage/library_storage.dart';
import 'pdf_reading_pages.dart';

/// Changes a book's cover as a recoverable workflow (UI/UX §8, BookCover):
///
/// 1. Make the new cover in a staging area (a re-encoded image, a drawn
///    PDF page, or the EPUB's own cover extracted again).
/// 2. Move it into `books/<id>/` under a new name, so cached images of the
///    old cover are never shown for the new one.
/// 3. Point the record at it. If that fails, the new file is deleted and
///    the book keeps its old cover.
/// 4. Delete the old cover file (best effort; an orphan is harmless).
///
/// Custom covers are named `custom-cover-<time>.png`; covers from the book
/// itself are `cover.<ext>`, as at import. Backups store the current cover
/// as `cover.<ext>`, so after a restore a custom cover counts as the
/// book's own.
class BookCoverService {
  BookCoverService({
    required this._storage,
    required this._books,
    required this._images,
    required this._pages,
    required this._inspector,
    required this._logger,
    this._clock = DateTime.now,
  });

  final LibraryStorage _storage;
  final BookRepository _books;
  final CoverImageProcessor _images;
  final PdfPageRenderer _pages;
  final PublicationInspector _inspector;
  final AppLogger _logger;
  final DateTime Function() _clock;

  /// Larger images are refused: the backup format's per-cover limit.
  static const int maxImageBytes = 32 * 1024 * 1024;

  /// Longest side of a stored custom cover, in pixels. Grid covers are at
  /// most about 450 px wide on a phone; this leaves room for tablets.
  static const int maxCoverDimension = 1200;

  /// Width at which PDF pages are drawn, for previews and covers alike.
  static const int pageRenderWidth = 900;

  static const String _customPrefix = 'custom-cover-';

  /// Whether [book] shows a cover the user chose, which can be reset.
  static bool hasCustomCover(Book book) {
    final cover = book.coverPath;
    return cover != null && cover.segments.last.startsWith(_customPrefix);
  }

  bool get canUsePdfPages => _pages.isSupported;

  /// Uses the image at [imagePath] (only read, never changed).
  Future<void> useImage(String bookId, String imagePath) async {
    final book = await _requireBook(bookId);
    final source = File(imagePath);
    final int size;
    try {
      size = await source.length();
    } on FileSystemException {
      throw const CoverError(CoverErrorKind.unreadableImage, 'unreadable');
    }
    if (size > maxImageBytes) {
      throw const CoverError(CoverErrorKind.imageTooLarge, 'over limit');
    }
    await _inStaging((area) async {
      final staged = _storage.stagedFile(area, 'cover.png');
      await _images.toCoverPng(
        imagePath,
        _storage.file(staged).path,
        maxDimension: maxCoverDimension,
      );
      await _install(book, staged, _customTarget(bookId));
    });
    _logger.info('cover.changed', fields: {'source': 'image'});
  }

  /// Opens a session for previewing the pages of a PDF book, drawn [width]
  /// pixels wide. Close it when done; it owns a staging area.
  Future<PdfPagePreviews> openPdfPages(
    String bookId, {
    int width = pageRenderWidth,
  }) async {
    final book = await _requireBook(bookId);
    if (book.format != PublicationFormat.pdf) {
      throw ArgumentError.value(bookId, 'bookId', 'is not a PDF');
    }
    final pdf = _storage.file(book.filePath);
    if (!await pdf.exists()) {
      throw const StorageError(StorageErrorKind.missingFile, 'no pdf');
    }
    final count = await _pages.pageCount(pdf.path);
    if (count < 1) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'no pages');
    }
    final area = await _storage.createStagingArea();
    return PdfPagePreviews._(this, book, pdf.path, count, area, width);
  }

  /// Opens the PDF book [bookId] for drawing its pages while it is read,
  /// [width] pixels wide, cropped to their printed part when [cropMargins]
  /// is set. Close it when done; it keeps the PDF open and owns a staging
  /// area.
  Future<PdfReadingPages> openReadingPages(
    String bookId, {
    required int width,
    required bool cropMargins,
  }) async {
    final book = await _requireBook(bookId);
    if (book.format != PublicationFormat.pdf) {
      throw ArgumentError.value(bookId, 'bookId', 'is not a PDF');
    }
    final pdf = _storage.file(book.filePath);
    if (!await pdf.exists()) {
      throw const StorageError(StorageErrorKind.missingFile, 'no pdf');
    }
    final session = await _pages.openSession(pdf.path);
    final ManagedPath area;
    try {
      if (session.pageCount < 1) {
        throw const CoverError(CoverErrorKind.pageUnavailable, 'no pages');
      }
      area = await _storage.createStagingArea();
    } on Object {
      await session.close();
      rethrow;
    }
    return PdfReadingPages(
      storage: _storage,
      session: session,
      area: area,
      width: width,
      cropMargins: cropMargins,
      logger: _logger,
    );
  }

  /// Uses page [pageIndex] (0-based) of [previews]' book.
  Future<void> usePdfPage(PdfPagePreviews previews, int pageIndex) async {
    final rendered = await previews._render(pageIndex);
    final book = await _requireBook(previews._book.id);
    await _inStaging((area) async {
      final staged = _storage.stagedFile(area, 'cover.png');
      try {
        await rendered.copy(_storage.file(staged).path);
      } on FileSystemException {
        throw const StorageError(StorageErrorKind.ioFailure, 'copy failed');
      }
      await _install(book, staged, _customTarget(book.id));
    });
    _logger.info('cover.changed', fields: {'source': 'pdf_page'});
  }

  /// Puts back the book's own cover: for EPUB, its cover extracted again
  /// from the file; for PDF (and EPUBs without one), the drawn cover. Does
  /// nothing when the cover is not a custom one.
  ///
  /// Throws [StorageError] `missingFile` when an EPUB's file is missing.
  Future<void> resetCover(String bookId) async {
    final book = await _requireBook(bookId);
    if (!hasCustomCover(book)) return;
    if (book.format == PublicationFormat.pdf) {
      await _setCover(book, null);
    } else {
      final epub = _storage.file(book.filePath);
      if (!await epub.exists()) {
        throw const StorageError(StorageErrorKind.missingFile, 'no epub');
      }
      await _inStaging((area) async {
        final details = await _inspector.inspect(
          epub.path,
          coverDirectory: _storage.file(area).path,
        );
        final extracted = details.coverFilePath;
        final name = extracted == null ? null : p.basename(extracted);
        final staged = name == null ? null : _storage.stagedFile(area, name);
        // Only a cover the inspector wrote inside this staging area.
        if (staged == null ||
            !p.equals(_storage.file(staged).path, extracted!)) {
          await _setCover(book, null);
          return;
        }
        final target = ManagedPath.join([
          ..._storage.bookDirectory(book.id).segments,
          name!,
        ]);
        // An original left behind by an earlier change is replaced.
        await _storage.deleteBookFile(target);
        await _install(book, staged, target);
      });
    }
    _logger.info('cover.reset');
  }

  Future<Book> _requireBook(String bookId) async {
    final book = await _books.getBook(bookId);
    if (book == null) {
      throw const DatabaseError(DatabaseErrorKind.notFound, 'no book');
    }
    return book;
  }

  ManagedPath _customTarget(String bookId) => ManagedPath.join([
    ..._storage.bookDirectory(bookId).segments,
    '$_customPrefix${_clock().microsecondsSinceEpoch}.png',
  ]);

  Future<void> _install(
    Book book,
    ManagedPath staged,
    ManagedPath target,
  ) async {
    await _storage.promote(staged, target);
    try {
      await _books.updateCoverPath(book.id, target);
    } on Object {
      await _deleteQuietly(target);
      rethrow;
    }
    await _deleteOld(book.coverPath, keep: target);
  }

  Future<void> _setCover(Book book, ManagedPath? cover) async {
    await _books.updateCoverPath(book.id, cover);
    await _deleteOld(book.coverPath, keep: cover);
  }

  Future<void> _deleteOld(
    ManagedPath? old, {
    required ManagedPath? keep,
  }) async {
    if (old == null || old == keep) return;
    await _deleteQuietly(old);
  }

  Future<void> _deleteQuietly(ManagedPath path) async {
    try {
      await _storage.deleteBookFile(path);
    } on StorageError catch (error) {
      // An unreferenced cover file wastes a little space and nothing else.
      _logger.warning('cover.cleanup_failed', error: error);
    }
  }

  Future<void> _inStaging(Future<void> Function(ManagedPath area) body) async {
    final area = await _storage.createStagingArea();
    try {
      await body(area);
    } finally {
      await _discard(area);
    }
  }

  /// Best effort: startup staging cleanup removes anything left behind.
  Future<void> _discard(ManagedPath area) async {
    try {
      await _storage.discardStagingArea(area);
    } on StorageError catch (error) {
      _logger.warning('cover.staging_cleanup_deferred', error: error);
    }
  }
}

/// Pages of one PDF drawn on demand for choosing a cover. Each page is
/// drawn once and kept until [close].
class PdfPagePreviews {
  PdfPagePreviews._(
    this._service,
    this._book,
    this._pdfPath,
    this.pageCount,
    this._area,
    this._width,
  );

  final BookCoverService _service;
  final Book _book;
  final String _pdfPath;
  final ManagedPath _area;
  final int _width;
  final Map<int, Future<File>> _drawn = {};
  bool _closed = false;

  final int pageCount;

  /// The drawn image of page [pageIndex] (0-based).
  Future<File> page(int pageIndex) => _render(pageIndex);

  Future<File> _render(int pageIndex) {
    if (_closed) throw StateError('previews are closed');
    RangeError.checkValueInInterval(pageIndex, 0, pageCount - 1, 'pageIndex');
    final cached = _drawn[pageIndex];
    if (cached != null) return cached;
    final drawing = _draw(pageIndex);
    _drawn[pageIndex] = drawing;
    // A page that failed is drawn again next time it is asked for.
    drawing.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_drawn[pageIndex], drawing)) _drawn.remove(pageIndex);
      },
    );
    return drawing;
  }

  Future<File> _draw(int pageIndex) async {
    final storage = _service._storage;
    final output = storage.file(
      storage.stagedFile(_area, 'page-$pageIndex.png'),
    );
    await _service._pages.renderPage(
      _pdfPath,
      pageIndex,
      output.path,
      width: _width,
    );
    return output;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    // Let pages still being drawn finish before deleting their folder.
    await Future.wait([
      for (final drawing in _drawn.values)
        drawing.then<void>((_) {}, onError: (Object _) {}),
    ]);
    await _service._discard(_area);
  }
}
