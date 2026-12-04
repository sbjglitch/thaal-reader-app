import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/entities/pdf_page_text.dart';

void main() {
  const cropped = PdfPageRegion(0.1, 0.2, 0.9, 0.8);

  test('a box on the page is placed on the cropped drawing', () {
    final box = pdfBoxWithin(const PdfPageRegion(0.1, 0.2, 0.5, 0.5), cropped);
    expect(box!.left, closeTo(0, 1e-9));
    expect(box.top, closeTo(0, 1e-9));
    expect(box.right, closeTo(0.5, 1e-9));
    expect(box.bottom, closeTo(0.5, 1e-9));
    expect(
      pdfBoxWithin(
        const PdfPageRegion(0.3, 0.4, 0.6, 0.5),
        PdfPageRegion.whole,
      ),
      const PdfPageRegion(0.3, 0.4, 0.6, 0.5),
    );
  });

  test('a box partly outside the drawing is clipped; one outside is null', () {
    final clipped = pdfBoxWithin(
      const PdfPageRegion(0.05, 0.5, 0.2, 0.6),
      cropped,
    );
    expect(clipped!.left, 0);
    expect(clipped.right, closeTo(0.125, 1e-9));
    expect(pdfBoxWithin(const PdfPageRegion(0, 0, 0.1, 0.1), cropped), isNull);
    expect(
      pdfBoxWithin(const PdfPageRegion(0.2, 0.85, 0.3, 0.9), cropped),
      isNull,
    );
  });

  test('a touch on the cropped drawing is a point on the page', () {
    final point = pdfPointOnPage(const PdfPagePoint(0.5, 0.5), cropped);
    expect(point.x, closeTo(0.5, 1e-9));
    expect(point.y, closeTo(0.5, 1e-9));
    final corner = pdfPointOnPage(const PdfPagePoint(0, 1), cropped);
    expect(corner.x, closeTo(0.1, 1e-9));
    expect(corner.y, closeTo(0.8, 1e-9));
  });

  test('a point and its box agree both ways', () {
    const word = PdfPageRegion(0.4, 0.3, 0.6, 0.35);
    final onDrawing = pdfBoxWithin(word, cropped)!;
    final centre = PdfPagePoint(
      (onDrawing.left + onDrawing.right) / 2,
      (onDrawing.top + onDrawing.bottom) / 2,
    );
    final back = pdfPointOnPage(centre, cropped);
    expect(back.x, closeTo(0.5, 1e-9));
    expect(back.y, closeTo(0.325, 1e-9));
  });
}
