import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/core/logging/app_logger.dart';
import 'package:thaal/data/database/app_database.dart';
import 'package:thaal/data/repositories/drift_book_repository.dart';
import 'package:thaal/domain/entities/book.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/managed_path.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/entities/pdf_page_text.dart';
import 'package:thaal/domain/repositories/book_repository.dart';
import 'package:thaal/domain/services/cover_image_processor.dart';
import 'package:thaal/domain/services/pdf_page_renderer.dart';
import 'package:thaal/services/library/book_cover_service.dart';
import 'package:thaal/services/storage/library_storage.dart';

import '../../support/fixtures.dart';
import '../import/import_service_test.dart' show FakeInspector;

/// Writes a marker instead of decoding, or fails when [fail] is set.
class _FakeImages implements CoverImageProcessor {
  bool fail = false;
  int? lastMaxDimension;

  @override
  Future<void> toCoverPng(
    String sourcePath,
    String outputPath, {
    required int maxDimension,
  }) async {
    if (fail) {
      throw const CoverError(CoverErrorKind.unreadableImage, 'fake');
    }
    lastMaxDimension = maxDimension;
    await File(outputPath).writeAsString('png:${File(sourcePath).path}');
  }
}

class _FakePages implements PdfPageRenderer {
  int pages = 3;
  bool supported = true;
  final failPages = <int>{};
  final rendered = <int>[];
  _FakeSession? session;

  /// Where each page's print is, for [grayPage]; the whole page is blank
  /// unless given. Pages in [failPages] cannot be looked at either.
  final print = <int, PdfPageRegion>{};

  /// Pages that can be drawn but not looked at.
  final failGray = <int>{};

  /// Every page's text, when it can be read: one line, each letter a
  /// thousandth of the page wide, so a point's x is its letter.
  String? text;

  @override
  bool get isSupported => supported;

  @override
  Future<int> pageCount(String pdfPath) async => pages;

  @override
  Future<PdfDrawingSession> openSession(String pdfPath) async =>
      session = _FakeSession(this);

  @override
  Future<void> renderPage(
    String pdfPath,
    int pageIndex,
    String outputPath, {
    required int width,
  }) async {
    if (failPages.contains(pageIndex)) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'fake');
    }
    rendered.add(pageIndex);
    await File(outputPath).writeAsString('page $pageIndex at $width');
  }
}

/// Draws pages as text naming the region drawn.
class _FakeSession implements PdfDrawingSession {
  _FakeSession(this._pages);

  final _FakePages _pages;
  final drawn = <int, PdfPageRegion>{};
  final looked = <int>[];
  bool closed = false;

  @override
  int get pageCount => _pages.pages;

  @override
  Future<void> drawPage(
    int pageIndex,
    String outputPath, {
    required int width,
    PdfPageRegion region = PdfPageRegion.whole,
  }) async {
    if (_pages.failPages.contains(pageIndex)) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'fake');
    }
    drawn[pageIndex] = region;
    await File(outputPath).writeAsString('page $pageIndex at $width');
  }

  final textRead = <int>[];

  @override
  bool get supportsText => _pages.text != null;

  @override
  Future<List<PdfPageTextRun>> pageText(int pageIndex) async {
    textRead.add(pageIndex);
    return [PdfPageTextRun(text: _pages.text!, boxes: const [])];
  }

  /// Only from the page's start, as [PdfReadingPages.sentenceAround] asks:
  /// up to and including the letter under [stop].
  @override
  Future<PdfTextSelection?> selectText(
    int pageIndex,
    PdfPagePoint? start,
    PdfPagePoint stop,
  ) async {
    if (start != null) throw UnimplementedError();
    final text = _pages.text!;
    final letter = (stop.x * 1000).floor();
    if (letter >= text.length) return null;
    return PdfTextSelection(
      text: text.substring(0, letter + 1),
      boxes: const [],
    );
  }

  @override
  Future<GrayPdfPage> grayPage(int pageIndex, {required int width}) async {
    if (_pages.failPages.contains(pageIndex) ||
        _pages.failGray.contains(pageIndex)) {
      throw const CoverError(CoverErrorKind.pageUnavailable, 'fake');
    }
    looked.add(pageIndex);
    const size = 200;
    final pixels = Uint8List(size * size)..fillRange(0, size * size, 255);
    final ink = _pages.print[pageIndex];
    if (ink != null) {
      for (var y = (ink.top * size).round(); y < ink.bottom * size; y++) {
        for (var x = (ink.left * size).round(); x < ink.right * size; x++) {
          pixels[y * size + x] = 0;
        }
      }
    }
    return GrayPdfPage(size, size, pixels);
  }

  @override
  Future<void> close() async => closed = true;
}

/// Fails cover updates, to exercise the rollback.
class _FailingCovers implements BookRepository {
  _FailingCovers(this._inner);

  final BookRepository _inner;

  @override
  Future<Book?> getBook(String bookId) => _inner.getBook(bookId);

  @override
  Future<void> updateCoverPath(String bookId, ManagedPath? coverPath) async =>
      throw const DatabaseError(DatabaseErrorKind.failure, 'fake');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory temp;
  late LibraryStorage storage;
  late AppDatabase db;
  late DriftBookRepository books;
  late _FakeImages images;
  late _FakePages pages;
  late FakeInspector inspector;
  var tick = 0;

  BookCoverService service({BookRepository? repository}) => BookCoverService(
    storage: storage,
    books: repository ?? books,
    images: images,
    pages: pages,
    inspector: inspector,
    logger: AppLogger(sink: (_) {}),
    clock: () => fixedTime.add(Duration(microseconds: ++tick)),
  );

  ManagedPath inBook(String name) =>
      ManagedPath.join(['books', 'book-1', name]);

  /// Adds book-1 with its publication file and, optionally, a cover file.
  Future<Book> addBook({
    PublicationFormat format = PublicationFormat.epub,
    String? cover,
    bool withFile = true,
  }) async {
    final base = sampleBook(format: format);
    final coverPath = cover == null ? null : inBook(cover);
    final book = Book(
      id: base.id,
      title: base.title,
      format: format,
      filePath: base.filePath,
      coverPath: coverPath,
      fileSizeBytes: base.fileSizeBytes,
      fileChecksum: base.fileChecksum,
      addedAt: base.addedAt,
      updatedAt: base.updatedAt,
    );
    await books.addBook(book);
    if (withFile) {
      await storage.file(book.filePath).create(recursive: true);
    }
    if (coverPath != null) {
      await storage.file(coverPath).create(recursive: true);
      await storage.file(coverPath).writeAsString('old cover');
    }
    return book;
  }

  Future<File> image(String name, {int size = 10}) async {
    final file = File('${temp.path}/picked/$name');
    await file.create(recursive: true);
    final handle = await file.open(mode: FileMode.write);
    await handle.truncate(size);
    await handle.close();
    return file;
  }

  Future<List<String>> bookFiles() async {
    final dir = Directory('${storage.root.path}/books/book-1');
    if (!await dir.exists()) return const [];
    return [await for (final entry in dir.list()) entry.uri.pathSegments.last]
      ..sort();
  }

  Future<List<FileSystemEntity>> staging() =>
      Directory('${storage.root.path}/staging').list().toList();

  Future<ManagedPath?> storedCover() async =>
      (await books.getBook('book-1'))!.coverPath;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('thaal_cover');
    storage = await LibraryStorage.open(Directory('${temp.path}/library'));
    db = openTestDatabase();
    books = DriftBookRepository(db);
    images = _FakeImages();
    pages = _FakePages();
    inspector = FakeInspector();
    tick = 0;
  });
  tearDown(() async {
    await db.close();
    await temp.delete(recursive: true);
  });

  group('image', () {
    test('replaces the cover and deletes the old file', () async {
      await addBook(cover: 'cover.jpg');
      final picked = await image('photo.jpg');

      await service().useImage('book-1', picked.path);

      final cover = (await storedCover())!;
      expect(cover.segments.last, startsWith('custom-cover-'));
      expect(cover.segments.last, endsWith('.png'));
      expect(await bookFiles(), [cover.segments.last, 'publication.epub']);
      expect(await storage.file(cover).readAsString(), 'png:${picked.path}');
      expect(images.lastMaxDimension, BookCoverService.maxCoverDimension);
      expect(await picked.exists(), isTrue, reason: 'source is only read');
      expect(await staging(), isEmpty);
      expect(
        BookCoverService.hasCustomCover((await books.getBook('book-1'))!),
        isTrue,
      );
    });

    test('each change gets a new file name', () async {
      await addBook();
      final picked = await image('photo.jpg');
      await service().useImage('book-1', picked.path);
      final first = await storedCover();
      await service().useImage('book-1', picked.path);
      final second = await storedCover();

      expect(second, isNot(first));
      expect(await bookFiles(), [second!.segments.last, 'publication.epub']);
    });

    test('works while the publication file is missing', () async {
      await addBook(withFile: false);
      await service().useImage('book-1', (await image('a.png')).path);
      expect(await storedCover(), isNotNull);
    });

    test('refuses images over the size limit, changing nothing', () async {
      await addBook(cover: 'cover.jpg');
      final big = await image(
        'big.jpg',
        size: BookCoverService.maxImageBytes + 1,
      );

      await expectLater(
        service().useImage('book-1', big.path),
        throwsA(
          isA<CoverError>().having(
            (e) => e.kind,
            'kind',
            CoverErrorKind.imageTooLarge,
          ),
        ),
      );
      expect(await storedCover(), inBook('cover.jpg'));
    });

    test('an undecodable image changes nothing and leaves no files', () async {
      await addBook(cover: 'cover.jpg');
      images.fail = true;

      await expectLater(
        service().useImage('book-1', (await image('x.jpg')).path),
        throwsA(isA<CoverError>()),
      );
      expect(await storedCover(), inBook('cover.jpg'));
      expect(await bookFiles(), ['cover.jpg', 'publication.epub']);
      expect(await staging(), isEmpty);
    });

    test('a failed database update removes the new file', () async {
      await addBook(cover: 'cover.jpg');

      await expectLater(
        service(repository: _FailingCovers(books))
            .useImage('book-1', (await image('x.jpg')).path),
        throwsA(isA<DatabaseError>()),
      );
      expect(await storedCover(), inBook('cover.jpg'));
      expect(await bookFiles(), ['cover.jpg', 'publication.epub']);
      expect(await staging(), isEmpty);
    });

    test('an unknown book reports notFound', () async {
      await expectLater(
        service().useImage('book-1', (await image('x.jpg')).path),
        throwsA(isA<DatabaseError>()),
      );
    });
  });

  group('PDF page', () {
    test('previews pages once each and uses the chosen one', () async {
      await addBook(format: PublicationFormat.pdf);
      final previews = await service().openPdfPages('book-1');
      expect(previews.pageCount, 3);

      final first = await previews.page(0);
      await previews.page(0);
      await previews.page(2);
      expect(pages.rendered, [0, 2]);
      expect(await first.readAsString(), 'page 0 at 900');

      await service().usePdfPage(previews, 2);
      final cover = (await storedCover())!;
      expect(await storage.file(cover).readAsString(), 'page 2 at 900');
      expect(pages.rendered, [0, 2], reason: 'the preview is reused');

      await previews.close();
      expect(await staging(), isEmpty);
    });

    test('a page that failed is drawn again when asked', () async {
      await addBook(format: PublicationFormat.pdf);
      final previews = await service().openPdfPages('book-1');
      pages.failPages.add(1);
      await expectLater(previews.page(1), throwsA(isA<CoverError>()));
      pages.failPages.clear();
      expect(await (await previews.page(1)).readAsString(), 'page 1 at 900');
      await previews.close();
    });

    test('pages outside the PDF are refused', () async {
      await addBook(format: PublicationFormat.pdf);
      final previews = await service().openPdfPages('book-1');
      expect(() => previews.page(3), throwsRangeError);
      expect(() => previews.page(-1), throwsRangeError);
      await previews.close();
      expect(() => previews.page(0), throwsStateError);
    });

    test('needs the PDF file', () async {
      await addBook(format: PublicationFormat.pdf, withFile: false);
      await expectLater(
        service().openPdfPages('book-1'),
        throwsA(
          isA<StorageError>().having(
            (e) => e.kind,
            'kind',
            StorageErrorKind.missingFile,
          ),
        ),
      );
      expect(await staging(), isEmpty);
    });

    test('a PDF without pages is refused', () async {
      await addBook(format: PublicationFormat.pdf);
      pages.pages = 0;
      await expectLater(
        service().openPdfPages('book-1'),
        throwsA(isA<CoverError>()),
      );
      expect(await staging(), isEmpty);
    });
  });

  group('reading pages', () {
    const text = PdfPageRegion(0.2, 0.1, 0.8, 0.9);

    test('the sentence around a selection is found in the page text', () async {
      await addBook(format: PublicationFormat.pdf);
      pages.text = 'One cat sat. Two cat ran. Three cat slept.';
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: false,
      );
      expect(reading.supportsText, isTrue);
      expect(await reading.drawnRegion(2), PdfPageRegion.whole);
      // The second "cat", at letters 17 to 19.
      final second = pages.text!.indexOf('cat', 10);
      PdfTextSelection cat(int at) => PdfTextSelection(
        text: 'cat',
        boxes: [PdfPageRegion(at / 1000, 0.1, (at + 3) / 1000, 0.12)],
      );
      expect(await reading.sentenceAround(2, cat(second)), 'Two cat ran.');
      expect(
        await reading.sentenceAround(2, cat(pages.text!.lastIndexOf('cat'))),
        'Three cat slept.',
      );
      // The page's text is read once.
      expect(pages.session!.textRead, [2]);
      // No box: no place to look from.
      expect(
        await reading.sentenceAround(
          2,
          const PdfTextSelection(text: 'cat', boxes: []),
        ),
        isNull,
      );
      await reading.close();
    });

    /// A book of 20 pages printed in [text], but for [wide] pages.
    Future<void> printed({Map<int, PdfPageRegion> wide = const {}}) async {
      await addBook(format: PublicationFormat.pdf);
      pages.pages = 20;
      for (var i = 0; i < 20; i++) {
        pages.print[i] = wide[i] ?? text;
      }
    }

    test('without cropping, pages are drawn whole, once each', () async {
      await printed();
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: false,
      );
      expect(reading.pageCount, 20);
      final page = await reading.page(4);
      await reading.page(4);
      expect(await page.readAsString(), 'page 4 at 1080');
      expect(pages.session!.drawn, {4: PdfPageRegion.whole});
      expect(pages.session!.looked, isEmpty);
      await reading.close();
    });

    test('cropped pages keep a little room around the print', () async {
      await printed();
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: true,
      );
      await reading.page(10);
      final region = pages.session!.drawn[10]!;
      expect(region.left, closeTo(0.18, 0.01));
      expect(region.right, closeTo(0.82, 0.01));
      expect(region.top, closeTo(0.08, 0.01));
      expect(region.bottom, closeTo(0.92, 0.01));
      // The sample pages are looked at once.
      final looked = [...pages.session!.looked];
      await reading.page(11);
      expect(pages.session!.looked.length, looked.length + 1);
      await reading.close();
    });

    test('a page printed wider is cropped less, never cut', () async {
      await printed(wide: {1: const PdfPageRegion(0.05, 0.1, 0.95, 0.9)});
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: true,
      );
      await reading.page(1);
      final region = pages.session!.drawn[1]!;
      expect(region.left, lessThanOrEqualTo(0.05));
      expect(region.right, greaterThanOrEqualTo(0.95));
      await reading.close();
    });

    test('a book whose print fills the page is drawn whole', () async {
      await printed();
      for (var i = 0; i < 20; i++) {
        pages.print[i] = const PdfPageRegion(0.01, 0.01, 0.99, 0.99);
      }
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: true,
      );
      await reading.page(3);
      expect(pages.session!.drawn[3], PdfPageRegion.whole);
      await reading.close();
    });

    test('a page whose print cannot be found is drawn whole', () async {
      await printed();
      pages.failGray.add(7);
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: true,
      );
      await reading.page(7);
      expect(pages.session!.drawn[7], PdfPageRegion.whole);
      await reading.close();
    });

    test('a part of a cropped page is drawn within its crop', () async {
      await printed();
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: true,
      );
      await reading.page(10);
      final crop = pages.session!.drawn[10]!;
      final first = await reading.drawPart(
        10,
        const PdfPageRegion(0.5, 0, 1, 0.5),
        width: 1080,
      );
      final part = pages.session!.drawn[10]!;
      expect(part.left, closeTo(crop.left + crop.width / 2, 1e-9));
      expect(part.right, closeTo(crop.right, 1e-9));
      expect(part.top, closeTo(crop.top, 1e-9));
      expect(part.bottom, closeTo(crop.top + crop.height / 2, 1e-9));

      // The next part replaces the last one's file.
      final second = await reading.drawPart(
        10,
        const PdfPageRegion(0, 0, 0.5, 0.5),
        width: 1080,
      );
      expect(await first.exists(), isFalse);
      expect(await second.exists(), isTrue);
      await reading.close();
    });

    test('closing closes the PDF and deletes the pages', () async {
      await printed();
      final reading = await service().openReadingPages(
        'book-1',
        width: 1080,
        cropMargins: true,
      );
      await reading.page(0);
      await reading.close();
      await reading.close();
      expect(pages.session!.closed, isTrue);
      expect(await staging(), isEmpty);
      expect(() => reading.page(0), throwsStateError);
    });

    test('a PDF without pages is closed again and refused', () async {
      await addBook(format: PublicationFormat.pdf);
      pages.pages = 0;
      await expectLater(
        service().openReadingPages('book-1', width: 1080, cropMargins: true),
        throwsA(isA<CoverError>()),
      );
      expect(pages.session!.closed, isTrue);
      expect(await staging(), isEmpty);
    });
  });

  group('reset', () {
    test('a PDF goes back to the drawn cover', () async {
      await addBook(format: PublicationFormat.pdf);
      await service().useImage('book-1', (await image('a.png')).path);

      await service().resetCover('book-1');

      expect(await storedCover(), isNull);
      expect(await bookFiles(), ['publication.pdf']);
    });

    test('an EPUB gets its own cover extracted again', () async {
      await addBook();
      await service().useImage('book-1', (await image('a.png')).path);
      inspector.writeCover = true;

      await service().resetCover('book-1');

      expect(await storedCover(), inBook('cover.jpg'));
      expect(await bookFiles(), ['cover.jpg', 'publication.epub']);
      expect(
        BookCoverService.hasCustomCover((await books.getBook('book-1'))!),
        isFalse,
      );
      expect(await staging(), isEmpty);
    });

    test('an original left behind is replaced', () async {
      await addBook(cover: 'cover.jpg');
      // As if the old cover's deletion had failed earlier.
      await service().useImage('book-1', (await image('a.png')).path);
      await storage.file(inBook('cover.jpg')).writeAsString('stale');
      inspector.writeCover = true;

      await service().resetCover('book-1');

      expect(await storedCover(), inBook('cover.jpg'));
      expect(await storage.file(inBook('cover.jpg')).readAsBytes(), [
        0xFF,
        0xD8,
        0xFF,
      ]);
    });

    test('an EPUB without its own cover gets the drawn one', () async {
      await addBook();
      await service().useImage('book-1', (await image('a.png')).path);

      await service().resetCover('book-1');

      expect(await storedCover(), isNull);
      expect(await bookFiles(), ['publication.epub']);
    });

    test('an EPUB whose file is missing keeps its custom cover', () async {
      await addBook(withFile: false);
      await service().useImage('book-1', (await image('a.png')).path);
      final custom = await storedCover();

      await expectLater(
        service().resetCover('book-1'),
        throwsA(isA<StorageError>()),
      );
      expect(await storedCover(), custom);
    });

    test('does nothing for a cover that is not custom', () async {
      await addBook(cover: 'cover.jpg');
      await service().resetCover('book-1');
      expect(await storedCover(), inBook('cover.jpg'));
      expect(inspector.calls, 0);
    });
  });
}
