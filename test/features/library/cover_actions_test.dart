import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/app/providers.dart';
import 'package:thaal/app/theme/app_theme.dart';
import 'package:thaal/core/errors/app_errors.dart';
import 'package:thaal/domain/entities/book.dart';
import 'package:thaal/domain/entities/enums.dart';
import 'package:thaal/domain/entities/managed_path.dart';
import 'package:thaal/features/library/application/library_items.dart';
import 'package:thaal/features/library/presentation/cover_actions.dart';
import 'package:thaal/services/import/document_picker.dart';
import 'package:thaal/services/library/book_cover_service.dart';

import '../../support/accessibility.dart';
import '../../support/fixtures.dart';
import '../../support/large_text.dart';

class _FakeCovers implements BookCoverService {
  bool pagesSupported = true;
  Object? failure;
  final imagesUsed = <String>[];
  final resets = <String>[];
  _FakePreviews? previews;
  final pagesUsed = <int>[];

  @override
  bool get canUsePdfPages => pagesSupported;

  @override
  Future<void> useImage(String bookId, String imagePath) async {
    if (failure case final error?) throw error;
    imagesUsed.add(imagePath);
  }

  @override
  Future<void> resetCover(String bookId) async {
    if (failure case final error?) throw error;
    resets.add(bookId);
  }

  @override
  Future<PdfPagePreviews> openPdfPages(
    String bookId, {
    int width = BookCoverService.pageRenderWidth,
  }) async {
    if (failure case final error?) throw error;
    return previews = _FakePreviews(5);
  }

  @override
  Future<void> usePdfPage(PdfPagePreviews previews, int pageIndex) async {
    pagesUsed.add(pageIndex);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Pages that never finish drawing (the picker shows a spinner), or fail
/// when [fail] is set; records which pages were asked for.
class _FakePreviews implements PdfPagePreviews {
  _FakePreviews(this.pageCount);

  @override
  final int pageCount;
  final requested = <int>[];
  bool fail = false;
  bool closed = false;

  @override
  Future<File> page(int pageIndex) {
    requested.add(pageIndex);
    if (fail) {
      return Future.error(
        const CoverError(CoverErrorKind.pageUnavailable, 'x'),
      );
    }
    return Completer<File>().future;
  }

  @override
  Future<void> close() async => closed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePicker implements DocumentPicker {
  ImportSource? nextImage;
  int released = 0;

  @override
  Future<ImportSource?> pickImage() async => nextImage;

  @override
  Future<void> releaseTemporaryFiles() async => released++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Book _book({PublicationFormat format = PublicationFormat.epub, String? cover}) {
  final base = sampleBook(format: format);
  return Book(
    id: base.id,
    title: base.title,
    authors: base.authors,
    format: base.format,
    filePath: base.filePath,
    coverPath: cover == null ? null : ManagedPath.parse(cover),
    fileSizeBytes: base.fileSizeBytes,
    fileChecksum: base.fileChecksum,
    addedAt: base.addedAt,
    updatedAt: base.updatedAt,
  );
}

void main() {
  late _FakeCovers covers;
  late _FakePicker picker;

  setUp(() {
    covers = _FakeCovers();
    picker = _FakePicker();
  });

  Future<void> openSheet(
    WidgetTester tester,
    Book book, {
    bool fileAvailable = true,
  }) async {
    final item = LibraryItem(book: book, fileAvailable: fileAvailable);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryItemsProvider.overrideWith((ref) => Stream.value([item])),
          bookCoverServiceProvider.overrideWithValue(covers),
          documentPickerProvider.overrideWithValue(picker),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                // Keeps the library stream listened to, as the screens do.
                ref.watch(libraryItemsProvider);
                return TextButton(
                  onPressed: () => showChangeCover(context, ref, book),
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  group('options', () {
    testWidgets('EPUB without a custom cover: image only', (tester) async {
      await openSheet(tester, _book(cover: 'books/book-1/cover.jpg'));
      expect(find.text('Choose an image'), findsOneWidget);
      expect(find.text('Use a page from the PDF'), findsNothing);
      expect(find.text('Remove custom cover'), findsNothing);
    });

    testWidgets('EPUB with a custom cover can go back to its own', (
      tester,
    ) async {
      await openSheet(tester, _book(cover: 'books/book-1/custom-cover-1.png'));
      expect(find.text('Remove custom cover'), findsOneWidget);
      expect(find.text('Go back to the book’s own cover'), findsOneWidget);
    });

    testWidgets('PDF offers its pages and the title cover', (tester) async {
      await openSheet(
        tester,
        _book(
          format: PublicationFormat.pdf,
          cover: 'books/book-1/custom-cover-1.png',
        ),
      );
      expect(find.text('Use a page from the PDF'), findsOneWidget);
      expect(find.text('Go back to the title cover'), findsOneWidget);
    });

    testWidgets('PDF pages are hidden when the file is missing', (
      tester,
    ) async {
      await openSheet(
        tester,
        _book(format: PublicationFormat.pdf),
        fileAvailable: false,
      );
      expect(find.text('Use a page from the PDF'), findsNothing);
    });

    testWidgets('PDF pages are hidden when drawing is unsupported', (
      tester,
    ) async {
      covers.pagesSupported = false;
      await openSheet(tester, _book(format: PublicationFormat.pdf));
      expect(find.text('Use a page from the PDF'), findsNothing);
    });
  });

  group('image', () {
    testWidgets('uses the chosen image and releases the picker copy', (
      tester,
    ) async {
      picker.nextImage = const ImportSource(name: 'a.png', path: '/tmp/a.png');
      await openSheet(tester, _book());
      await tester.tap(find.text('Choose an image'));
      await tester.pumpAndSettle();

      expect(covers.imagesUsed, ['/tmp/a.png']);
      expect(picker.released, 1);
      expect(find.text('Cover updated.'), findsOneWidget);
      expect(find.text('Updating cover…'), findsNothing);
    });

    testWidgets('cancelling the picker changes nothing', (tester) async {
      await openSheet(tester, _book());
      await tester.tap(find.text('Choose an image'));
      await tester.pumpAndSettle();

      expect(covers.imagesUsed, isEmpty);
      expect(picker.released, 1);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('a failure is explained', (tester) async {
      picker.nextImage = const ImportSource(name: 'a.gif', path: '/tmp/a');
      covers.failure = const CoverError(CoverErrorKind.unreadableImage, 'x');
      await openSheet(tester, _book());
      await tester.tap(find.text('Choose an image'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'That file could not be read as an image. The cover was not changed.',
        ),
        findsOneWidget,
      );
      expect(find.text('Updating cover…'), findsNothing);
    });
  });

  testWidgets('removing a custom cover resets it', (tester) async {
    await openSheet(tester, _book(cover: 'books/book-1/custom-cover-1.png'));
    await tester.tap(find.text('Remove custom cover'));
    await tester.pumpAndSettle();

    expect(covers.resets, ['book-1']);
    expect(find.text('Custom cover removed.'), findsOneWidget);
  });

  group('PDF page', () {
    testWidgets('choosing a page uses it and closes the previews', (
      tester,
    ) async {
      await openSheet(tester, _book(format: PublicationFormat.pdf));
      await tester.tap(find.text('Use a page from the PDF'));
      // The pages never finish drawing, so the spinner never settles.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      final previews = covers.previews!;
      expect(find.text('Choose a page'), findsOneWidget);
      await expectAccessible(tester);
      expect(find.text('Page 1 of 5'), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              find.widgetWithIcon(IconButton, Icons.chevron_left),
            )
            .onPressed,
        isNull,
      );

      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      await tester.tap(find.byTooltip('Next page'));
      await tester.pump();
      expect(find.text('Page 3 of 5'), findsOneWidget);
      expect(previews.requested, [0, 1, 2]);

      await tester.tap(find.text('Use page 3'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(covers.pagesUsed, [2]);
      expect(previews.closed, isTrue);
      expect(find.text('Cover updated.'), findsOneWidget);
    });

    testWidgets('a page that fails can be tried again', (tester) async {
      final previews = _FakePreviews(2)..fail = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: PdfPagePicker(previews: previews)),
        ),
      );
      await tester.pump();

      expect(find.text('This page could not be shown.'), findsOneWidget);
      // Two pages: buttons only, no slider.
      expect(find.byType(Slider), findsNothing);
      previews.fail = false;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      // A spinner while it is drawn again, not the old error.
      expect(find.text('This page could not be shown.'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(previews.requested, [0, 0]);
    });

    testWidgets('a protected PDF is explained', (tester) async {
      covers.failure = const CoverError(CoverErrorKind.protectedPdf, 'x');
      await openSheet(tester, _book(format: PublicationFormat.pdf));
      await tester.tap(find.text('Use a page from the PDF'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'This PDF is password-protected, so its pages cannot be used as a cover.',
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('the options and page chooser fit a small phone', (tester) async {
    useSmallPhoneWithLargeText(tester);
    await openSheet(
      tester,
      _book(
        format: PublicationFormat.pdf,
        cover: 'books/book-1/custom-cover-1.png',
      ),
    );
    expect(find.text('Go back to the title cover'), findsOneWidget);
    await tester.ensureVisible(find.text('Use a page from the PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use a page from the PDF'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Page 1 of 5'), findsOneWidget);
    expect(find.text('Use page 1'), findsOneWidget);
  });
}
