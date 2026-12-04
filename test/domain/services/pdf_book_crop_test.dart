import 'package:flutter_test/flutter_test.dart';
import 'package:thaal/domain/entities/pdf_page_region.dart';
import 'package:thaal/domain/services/pdf_book_crop.dart';

const pad = PdfBookCrop.padding;

Matcher region(double left, double top, double right, double bottom) =>
    isA<PdfPageRegion>()
        .having((r) => r.left, 'left', closeTo(left, 1e-9))
        .having((r) => r.top, 'top', closeTo(top, 1e-9))
        .having((r) => r.right, 'right', closeTo(right, 1e-9))
        .having((r) => r.bottom, 'bottom', closeTo(bottom, 1e-9));

void main() {
  group('crop from samples', () {
    test('pages printed alike crop to their print and a little room', () {
      final crop = PdfBookCrop.fromSamples({
        for (var i = 10; i < 16; i++)
          i: const PdfPageRegion(0.1, 0.1, 0.9, 0.9),
      })!;
      final expected = region(0.1 - pad, 0.1 - pad, 0.9 + pad, 0.9 + pad);
      expect(crop.odd, expected);
      expect(crop.even, expected);
    });

    test('odd and even pages keep their own side, at the same size', () {
      final crop = PdfBookCrop.fromSamples({
        // Odd pages (even indexes): print to the right, a little narrower.
        for (var i = 10; i < 20; i += 2)
          i: const PdfPageRegion(0.2, 0.1, 0.9, 0.9),
        // Even pages: print to the left.
        for (var i = 11; i < 20; i += 2)
          i: const PdfPageRegion(0.1, 0.1, 0.85, 0.9),
      })!;
      expect(crop.odd.width, closeTo(crop.even.width, 1e-9));
      expect(crop.odd.height, closeTo(crop.even.height, 1e-9));
      expect(crop.odd.width, closeTo(0.75 + 2 * pad, 1e-9));
      // Each still holds its own print.
      expect(
        crop.odd.contains(const PdfPageRegion(0.2, 0.1, 0.9, 0.9)),
        isTrue,
      );
      expect(
        crop.even.contains(const PdfPageRegion(0.1, 0.1, 0.85, 0.9)),
        isTrue,
      );
      expect(crop.odd.left, greaterThan(crop.even.left));
    });

    test('a page printed over much more of it does not count', () {
      final crop = PdfBookCrop.fromSamples({
        for (var i = 10; i < 20; i++)
          i: const PdfPageRegion(0.1, 0.1, 0.9, 0.9),
        // A full-page picture.
        20: PdfPageRegion.whole,
      })!;
      expect(crop.odd, region(0.1 - pad, 0.1 - pad, 0.9 + pad, 0.9 + pad));
    });

    test('a slightly wider page widens the crop', () {
      final crop = PdfBookCrop.fromSamples({
        for (var i = 10; i < 20; i++)
          i: const PdfPageRegion(0.1, 0.1, 0.9, 0.9),
        12: const PdfPageRegion(0.08, 0.1, 0.92, 0.9),
      })!;
      expect(crop.odd.left, closeTo(0.08 - pad, 1e-9));
      expect(crop.odd.right, closeTo(0.92 + pad, 1e-9));
    });

    test('blank pages are left out', () {
      final crop = PdfBookCrop.fromSamples({
        10: null,
        11: const PdfPageRegion(0.2, 0.2, 0.8, 0.8),
      })!;
      expect(crop.odd, crop.even);
      expect(crop.odd, region(0.2 - pad, 0.2 - pad, 0.8 + pad, 0.8 + pad));
    });

    test('nothing is cropped when the margins are thin', () {
      expect(
        PdfBookCrop.fromSamples({
          for (var i = 0; i < 6; i++)
            i: const PdfPageRegion(0.01, 0.01, 0.99, 0.99),
        }),
        isNull,
      );
    });

    test('a crop of the top and bottom alone is kept', () {
      final crop = PdfBookCrop.fromSamples({
        for (var i = 0; i < 6; i++)
          i: const PdfPageRegion(0.01, 0.2, 0.99, 0.8),
      });
      expect(crop, isNotNull);
      expect(crop!.odd.height, closeTo(0.6 + 2 * pad, 1e-9));
    });

    test('a book with no printed sample is not cropped', () {
      expect(PdfBookCrop.fromSamples({0: null, 1: null}), isNull);
      expect(PdfBookCrop.fromSamples({}), isNull);
    });
  });

  group('crop of a page', () {
    const crop = PdfBookCrop(
      odd: PdfPageRegion(0.15, 0.1, 0.9, 0.9),
      even: PdfPageRegion(0.1, 0.1, 0.85, 0.9),
    );

    test('odd and even pages take their own region', () {
      expect(crop.forPage(0), crop.odd);
      expect(crop.forPage(1), crop.even);
      expect(crop.forPage(192), crop.odd);
    });

    test('print inside the region keeps it', () {
      expect(
        crop.forPage(2, inkBounds: const PdfPageRegion(0.2, 0.15, 0.85, 0.85)),
        crop.odd,
      );
    });

    test('print reaching outside it is never cut off', () {
      const wide = PdfPageRegion(0.05, 0.15, 0.95, 0.85);
      final page = crop.forPage(2, inkBounds: wide);
      expect(page.contains(wide.padded(pad)), isTrue);
      expect(page.contains(crop.odd), isTrue);
    });
  });

  group('sample pages', () {
    test('a short book samples every page', () {
      expect(pdfCropSamplePages(5), [0, 1, 2, 3, 4]);
    });

    test('a long book samples its middle, spread out', () {
      final pages = pdfCropSamplePages(527);
      expect(pages, hasLength(12));
      expect(pages.first, 52);
      expect(pages.last, 474);
      expect(pages, orderedEquals([...pages]..sort()));
    });

    test('pages are never sampled twice', () {
      final pages = pdfCropSamplePages(14);
      expect(pages.toSet(), hasLength(pages.length));
      expect(pages.every((p) => p >= 0 && p < 14), isTrue);
    });
  });

  group('regions', () {
    test('resizing keeps the centre and stays on the page', () {
      expect(
        const PdfPageRegion(0.4, 0.4, 0.6, 0.6).resized(0.4, 0.2),
        region(0.3, 0.4, 0.7, 0.6),
      );
      expect(
        const PdfPageRegion(0.0, 0.0, 0.2, 0.2).resized(0.4, 0.4),
        region(0, 0, 0.4, 0.4),
      );
      expect(
        const PdfPageRegion(0.9, 0.5, 1, 0.6).resized(0.3, 0.1),
        region(0.7, 0.5, 1, 0.6),
      );
    });

    test('padding stays on the page', () {
      expect(
        const PdfPageRegion(0.01, 0.5, 0.99, 0.6).padded(0.02),
        region(0, 0.48, 1, 0.62),
      );
    });
  });
}
