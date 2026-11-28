import '../entities/pdf_page_region.dart';
import '../entities/pdf_page_text.dart';

/// Draws single pages of a PDF to images: for choosing a page as a book's
/// cover, and (through [openSession]) for showing pages while reading.
/// Separate from the reader engine, which has no page rendering API.
abstract interface class PdfPageRenderer {
  /// Whether this platform can draw PDF pages. The option is hidden when it
  /// cannot.
  bool get isSupported;

  /// The number of pages in the PDF at [pdfPath]. Throws `CoverError`
  /// (`protectedPdf` or `pageUnavailable`) when the file cannot be read.
  Future<int> pageCount(String pdfPath);

  /// Draws page [pageIndex] (0-based) on white, [width] pixels wide, as a
  /// PNG at [outputPath]. Throws `CoverError` when it cannot.
  Future<void> renderPage(
    String pdfPath,
    int pageIndex,
    String outputPath, {
    required int width,
  });

  /// Opens the PDF at [pdfPath] for drawing many pages, keeping it open
  /// until the session is closed. Throws `CoverError` as [pageCount] does.
  Future<PdfDrawingSession> openSession(String pdfPath);
}

/// One PDF kept open while it is read. Drawing calls run one at a time, in
/// the order made. Every call throws `CoverError` (`pageUnavailable`) when
/// it cannot draw, including after [close].
abstract interface class PdfDrawingSession {
  int get pageCount;

  /// Draws [region] of page [pageIndex] (0-based) on white, [width] pixels
  /// wide (its height follows the region's shape), as a PNG at
  /// [outputPath].
  Future<void> drawPage(
    int pageIndex,
    String outputPath, {
    required int width,
    PdfPageRegion region = PdfPageRegion.whole,
  });

  /// Page [pageIndex] (0-based) drawn [width] pixels wide in shades of
  /// grey, for finding its margins.
  Future<GrayPdfPage> grayPage(int pageIndex, {required int width});

  /// Whether this platform can read the text of a page ([pageText],
  /// [selectText]). False on Android before 15, where they throw.
  bool get supportsText;

  /// The text of page [pageIndex] in the order the PDF gives it, with its
  /// boxes; empty for a page without text (a scanned page).
  Future<List<PdfPageTextRun>> pageText(int pageIndex);

  /// The text from [start] to [stop] on page [pageIndex], or null when
  /// there is none; when they are the same point, the word under it. With
  /// no [start], from the beginning of the page's text.
  Future<PdfTextSelection?> selectText(
    int pageIndex,
    PdfPagePoint? start,
    PdfPagePoint stop,
  );

  /// Closes the PDF. Safe to call more than once.
  Future<void> close();
}
