import 'dart:math' as math;

import '../entities/pdf_page_region.dart';

/// How a PDF book's pages are cropped to their printed part, so the text
/// fills the screen (as ReadEra does).
///
/// One region for odd pages and one for even ones, since printed books
/// shift their text towards the spine, alternately left and right. Both
/// are the same size, so the text is the same size on every page. A page
/// whose own print reaches outside its region (a wide table, a full-page
/// picture) is cropped less instead: nothing printed is ever cut off.
final class PdfBookCrop {
  const PdfBookCrop({required this.odd, required this.even});

  /// Room left around the print, as a share of the page's width at the
  /// sides and of its height at the top and bottom.
  static const padding = 0.02;

  /// A crop smaller than this, as a share of the page's width and of its
  /// height, is not worth doing.
  static const minimumSaving = 0.05;

  /// Pages 1, 3, 5... (indexes 0, 2, 4...).
  final PdfPageRegion odd;

  /// Pages 2, 4, 6...
  final PdfPageRegion even;

  /// The crop of page [pageIndex] (0-based) whose printed part is
  /// [inkBounds] (from `pdfInkBounds`), if known.
  PdfPageRegion forPage(int pageIndex, {PdfPageRegion? inkBounds}) {
    final region = pageIndex.isEven ? odd : even;
    if (inkBounds == null) return region;
    final print = inkBounds.padded(padding);
    return region.contains(print) ? region : region.union(print);
  }

  /// The crop for a book whose sampled pages (by 0-based index) have the
  /// printed parts [inkBounds] (null for a blank page), or null when
  /// cropping would gain little.
  ///
  /// Pages printed over a much larger area than is usual for the book (a
  /// cover, a full-page picture) do not count; [forPage] still keeps their
  /// print whole.
  static PdfBookCrop? fromSamples(Map<int, PdfPageRegion?> inkBounds) {
    PdfPageRegion? side(bool odd) {
      final regions = [
        for (final MapEntry(key: index, value: bounds) in inkBounds.entries)
          if (bounds != null && index.isEven == odd) bounds,
      ];
      if (regions.isEmpty) return null;
      final areas = regions.map((region) => region.area).toList()..sort();
      final usual = areas[areas.length ~/ 2];
      final typical = regions.length < 3
          ? regions
          : regions.where((region) => region.area <= usual * 1.5).toList();
      return typical.reduce((a, b) => a.union(b)).padded(padding);
    }

    final odd = side(true);
    final even = side(false);
    if (odd == null && even == null) return null;
    var oddRegion = odd ?? even!;
    var evenRegion = even ?? odd!;
    final width = math.max(oddRegion.width, evenRegion.width);
    final height = math.max(oddRegion.height, evenRegion.height);
    if (width > 1 - minimumSaving && height > 1 - minimumSaving) return null;
    oddRegion = oddRegion.resized(width, height);
    evenRegion = evenRegion.resized(width, height);
    return PdfBookCrop(odd: oddRegion, even: evenRegion);
  }
}

/// Which pages (0-based) of a book of [pageCount] pages to sample for its
/// crop: up to [count], spread over the middle of the book, past the front
/// matter (the cover, the title page) and before the back matter; every
/// page of a short book.
List<int> pdfCropSamplePages(int pageCount, {int count = 12}) {
  if (pageCount <= count) return [for (var i = 0; i < pageCount; i++) i];
  final first = (pageCount * 0.1).floor();
  final last = (pageCount * 0.9).ceil() - 1;
  final span = last - first;
  return {
    for (var i = 0; i < count; i++) first + (span * i / (count - 1)).round(),
  }.toList();
}
