import 'dart:ui';

import '../../../domain/entities/enums.dart';
import '../../../domain/entities/reader_preferences.dart';

/// Colour filters laid over the PDF engine's view (READER_ENGINE_SPIKE.md
/// finding 18). The engine has no colour settings for PDF, so the app
/// recolours what it draws.
abstract final class PdfPageFilter {
  /// Leaves the page as it is. The live page then is not drawn through a
  /// filter at all (`PageColorFilter`).
  static const ColorFilter none = ColorFilter.matrix(_none);
  static const _none = <double>[
    1, 0, 0, 0, 0, //
    0, 1, 0, 0, 0, //
    0, 0, 1, 0, 0, //
    0, 0, 0, 1, 0, //
  ];

  /// Plain inversion: white paper becomes black, and every colour becomes
  /// its opposite (orange turns blue).
  static const ColorFilter invertAll = ColorFilter.matrix(_invertAll);
  static const _invertAll = <double>[
    -1, 0, 0, 0, 255, //
    0, -1, 0, 0, 255, //
    0, 0, -1, 0, 255, //
    0, 0, 0, 1, 0, //
  ];

  /// Inversion followed by a 180° hue rotation (the W3C `hueRotate`
  /// matrix), folded into one matrix: light and dark swap, but hues stay,
  /// so an orange picture stays orange. White still becomes black.
  static const ColorFilter keepColors = ColorFilter.matrix(_keepColors);
  static const _keepColors = <double>[
    0.574, -1.430, -0.144, 0, 255, //
    -0.426, -0.430, -0.144, 0, 255, //
    -0.426, -1.430, 0.856, 0, 255, //
    0, 0, 0, 1, 0, //
  ];

  /// [color] as one of these filters draws it, for painting a plain colour
  /// that matches a filtered page without drawing it through the filter.
  static Color recolor(ColorFilter filter, Color color) {
    final matrix = filter == invertAll
        ? _invertAll
        : filter == keepColors
        ? _keepColors
        : _none;
    final channels = [color.r, color.g, color.b, color.a];
    double row(int index) {
      var value = matrix[index * 5 + 4] / 255;
      for (var column = 0; column < 4; column++) {
        value += matrix[index * 5 + column] * channels[column];
      }
      return value.clamp(0.0, 1.0);
    }

    return Color.from(
      red: row(0),
      green: row(1),
      blue: row(2),
      alpha: row(3),
      colorSpace: color.colorSpace,
    );
  }

  static ColorFilter forPage(PdfTheme theme, PdfDarkStyle style) =>
      switch (theme) {
        PdfTheme.light => none,
        PdfTheme.dark => switch (style) {
          PdfDarkStyle.invertAll => invertAll,
          PdfDarkStyle.keepColors => keepColors,
        },
      };
}
