import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/features/reader/presentation/pdf_page_filter.dart';

void main() {
  const white = Color(0xFFFFFFFF);
  const orange = Color(0xFFFF8000);

  test('no filter leaves a colour as it is', () {
    expect(PdfPageFilter.recolor(PdfPageFilter.none, orange), orange);
  });

  test('both dark styles turn white paper black', () {
    for (final filter in [PdfPageFilter.invertAll, PdfPageFilter.keepColors]) {
      expect(
        PdfPageFilter.recolor(filter, white).toARGB32(),
        0xFF000000,
        reason: '$filter',
      );
    }
  });

  test('plain inversion turns a colour to its opposite', () {
    expect(
      PdfPageFilter.recolor(PdfPageFilter.invertAll, orange).toARGB32(),
      0xFF007FFF,
    );
  });

  test('opacity is kept', () {
    expect(
      PdfPageFilter.recolor(
        PdfPageFilter.invertAll,
        const Color(0x80FFFFFF),
      ).toARGB32(),
      0x80000000,
    );
  });
}
