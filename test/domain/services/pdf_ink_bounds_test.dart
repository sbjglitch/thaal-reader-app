import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/services/pdf_ink_bounds.dart';

/// A white page [width] x [height] with [ink] pixels set to [shade].
GrayPdfPage page(
  int width,
  int height, {
  Iterable<(int, int)> ink = const [],
  int shade = 0,
}) {
  final pixels = Uint8List(width * height)..fillRange(0, width * height, 255);
  for (final (x, y) in ink) {
    pixels[y * width + x] = shade;
  }
  return GrayPdfPage(width, height, pixels);
}

/// Every pixel of the rectangle from ([left], [top]) up to, not including,
/// ([right], [bottom]).
Iterable<(int, int)> block(int left, int top, int right, int bottom) sync* {
  for (var y = top; y < bottom; y++) {
    for (var x = left; x < right; x++) {
      yield (x, y);
    }
  }
}

void main() {
  test('a blank page has no printed part', () {
    expect(pdfInkBounds(page(100, 150)), isNull);
  });

  test('the printed part is every row and column with ink', () {
    final bounds = pdfInkBounds(page(100, 200, ink: block(10, 20, 90, 180)));
    expect(bounds, const PdfPageRegion(0.1, 0.1, 0.9, 0.9));
  });

  test('a page number below the text is kept', () {
    final bounds = pdfInkBounds(
      page(
        100,
        200,
        ink: [...block(10, 20, 90, 150), ...block(48, 180, 52, 186)],
      ),
    );
    expect(bounds, const PdfPageRegion(0.1, 0.1, 0.9, 0.93));
  });

  test('light grey, such as paper texture, is not ink', () {
    expect(
      pdfInkBounds(page(100, 150, ink: block(0, 0, 100, 150), shade: 240)),
      isNull,
    );
  });

  test('grey text drawn small is ink', () {
    final bounds = pdfInkBounds(
      page(100, 150, ink: block(20, 30, 80, 120), shade: 200),
    );
    expect(bounds, const PdfPageRegion(0.2, 0.2, 0.8, 0.8));
  });

  test('a lone speck does not widen the printed part', () {
    final bounds = pdfInkBounds(
      page(600, 800, ink: [...block(60, 80, 540, 720), (5, 5)]),
    );
    expect(bounds, const PdfPageRegion(0.1, 0.1, 0.9, 0.9));
  });
}
