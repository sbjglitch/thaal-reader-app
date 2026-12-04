import 'pdf_page_region.dart';

/// A point on a PDF page, as fractions of its width and height (0 at the
/// left and top).
final class PdfPagePoint {
  const PdfPagePoint(this.x, this.y)
    : assert(0 <= x && x <= 1),
      assert(0 <= y && y <= 1);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      other is PdfPagePoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'PdfPagePoint($x, $y)';
}

/// A piece of a PDF page's text and the boxes it covers on the page.
/// [text] is the reader's own content: never log it.
final class PdfPageTextRun {
  const PdfPageTextRun({required this.text, required this.boxes});

  final String text;
  final List<PdfPageRegion> boxes;
}

/// Text selected on a PDF page and the boxes it covers. [text] is the
/// reader's own content: never log it.
final class PdfTextSelection {
  const PdfTextSelection({required this.text, required this.boxes});

  final String text;
  final List<PdfPageRegion> boxes;
}

/// [box] (on the whole page) as a part of [drawn], the part of the page an
/// image shows: where to draw it over that image. Clipped to [drawn]; null
/// when it lies outside.
PdfPageRegion? pdfBoxWithin(PdfPageRegion box, PdfPageRegion drawn) {
  double x(double value) => ((value - drawn.left) / drawn.width).clamp(0, 1);
  double y(double value) => ((value - drawn.top) / drawn.height).clamp(0, 1);
  final left = x(box.left);
  final right = x(box.right);
  final top = y(box.top);
  final bottom = y(box.bottom);
  if (left >= right || top >= bottom) return null;
  return PdfPageRegion(left, top, right, bottom);
}

/// [point] on an image showing the part [drawn] of the page, as a point
/// on the whole page: where a finger on the drawn page touches the PDF.
PdfPagePoint pdfPointOnPage(PdfPagePoint point, PdfPageRegion drawn) =>
    PdfPagePoint(
      (drawn.left + point.x * drawn.width).clamp(0, 1),
      (drawn.top + point.y * drawn.height).clamp(0, 1),
    );
