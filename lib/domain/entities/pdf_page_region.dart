import 'dart:math' as math;
import 'dart:typed_data';

/// A part of a PDF page, as fractions of its width and height (0 at the
/// left and top, 1 at the right and bottom).
final class PdfPageRegion {
  const PdfPageRegion(this.left, this.top, this.right, this.bottom)
    : assert(0 <= left && left < right && right <= 1),
      assert(0 <= top && top < bottom && bottom <= 1);

  /// The whole page.
  static const whole = PdfPageRegion(0, 0, 1, 1);

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
  double get area => width * height;

  /// Whether [other] lies inside this region.
  bool contains(PdfPageRegion other) =>
      other.left >= left &&
      other.top >= top &&
      other.right <= right &&
      other.bottom <= bottom;

  /// The smallest region holding both this one and [other].
  PdfPageRegion union(PdfPageRegion other) => PdfPageRegion(
    math.min(left, other.left),
    math.min(top, other.top),
    math.max(right, other.right),
    math.max(bottom, other.bottom),
  );

  /// Grown by [by] of the page's width at the sides and of its height at
  /// the top and bottom, staying on the page.
  PdfPageRegion padded(double by) => PdfPageRegion(
    math.max(0, left - by),
    math.max(0, top - by),
    math.min(1, right + by),
    math.min(1, bottom + by),
  );

  /// A region [newWidth] by [newHeight] (no smaller than this one) with the
  /// same centre, moved as little as needed to stay on the page.
  PdfPageRegion resized(double newWidth, double newHeight) {
    final w = math.min(1.0, math.max(width, newWidth));
    final h = math.min(1.0, math.max(height, newHeight));
    final x = ((left + right - w) / 2).clamp(0.0, 1 - w);
    final y = ((top + bottom - h) / 2).clamp(0.0, 1 - h);
    return PdfPageRegion(x, y, math.min(1, x + w), math.min(1, y + h));
  }

  @override
  bool operator ==(Object other) =>
      other is PdfPageRegion &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() => 'PdfPageRegion($left, $top, $right, $bottom)';
}

/// A PDF page drawn small in shades of grey, for finding its margins: one
/// byte per pixel, row by row, 0 black and 255 white.
final class GrayPdfPage {
  GrayPdfPage(this.width, this.height, this.pixels)
    : assert(width > 0 && height > 0),
      assert(pixels.length == width * height);

  final int width;
  final int height;
  final Uint8List pixels;

  int at(int x, int y) => pixels[y * width + x];
}
