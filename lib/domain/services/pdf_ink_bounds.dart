import 'dart:math' as math;

import '../entities/pdf_page_region.dart';

/// Where the printed part of [page] is: the smallest region holding every
/// row and column with ink in it, or null for a blank page.
///
/// A pixel is ink when darker than [inkBelow] (text drawn this small is
/// grey, not black). A row or column counts only when at least [noise] of
/// its pixels are ink (and at least one), so stray specks, such as dust in
/// a scanned page, do not widen the region.
PdfPageRegion? pdfInkBounds(
  GrayPdfPage page, {
  int inkBelow = 230,
  double noise = 0.002,
}) {
  final rows = List.filled(page.height, 0);
  final columns = List.filled(page.width, 0);
  for (var y = 0; y < page.height; y++) {
    for (var x = 0; x < page.width; x++) {
      if (page.at(x, y) < inkBelow) {
        rows[y]++;
        columns[x]++;
      }
    }
  }
  final rowMinimum = math.max(1, (page.width * noise).ceil());
  final columnMinimum = math.max(1, (page.height * noise).ceil());
  final top = rows.indexWhere((count) => count >= rowMinimum);
  final left = columns.indexWhere((count) => count >= columnMinimum);
  if (top < 0 || left < 0) return null;
  final bottom = rows.lastIndexWhere((count) => count >= rowMinimum);
  final right = columns.lastIndexWhere((count) => count >= columnMinimum);
  return PdfPageRegion(
    left / page.width,
    top / page.height,
    (right + 1) / page.width,
    (bottom + 1) / page.height,
  );
}
