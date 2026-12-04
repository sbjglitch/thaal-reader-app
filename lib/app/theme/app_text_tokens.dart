import 'package:flutter/material.dart';

import 'app_color_tokens.dart';

/// Type scale from docs/UI_UX_SPECIFICATION.md §4, mapped onto Material's
/// [TextTheme] slots. Titles use Fraunces, everything else Inter; both are
/// bundled variable fonts.
///
/// | Spec style  | TextTheme slot  | Font     |
/// |-------------|-----------------|----------|
/// | Display     | displaySmall    | Fraunces |
/// | Heading 1   | headlineSmall   | Fraunces |
/// | Heading 2   | titleLarge      | Fraunces |
/// | Heading 3   | titleMedium     | Inter    |
/// | Body        | bodyLarge (16), bodyMedium (14) | Inter |
/// | Body small  | bodySmall       | Inter    |
/// | Label       | labelMedium     | Inter    |
/// | Caption     | labelSmall      | Inter    |
///
/// `labelLarge` (14, medium) is used by Material buttons; the spec has no
/// button style, so it follows the label weight at body size.
abstract final class AppTextTokens {
  static const sans = 'Inter';
  static const serif = 'Fraunces';

  static const _semibold = FontWeight.w600;
  static const _medium = FontWeight.w500;
  static const _regular = FontWeight.w400;

  /// Fraunces at [size]. Its optical-size axis follows the font size, as
  /// browsers do, so small titles get sturdier strokes than large ones.
  static TextStyle serifStyle(
    double size, {
    FontWeight weight = _semibold,
    double? height,
    double letterSpacing = 0,
    Color? color,
  }) => TextStyle(
    fontFamily: serif,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: letterSpacing,
    color: color,
    fontVariations: [FontVariation('opsz', size.clamp(9, 144).toDouble())],
  );

  static TextTheme textTheme(AppColorTokens colors) {
    TextStyle style(double size, FontWeight weight, Color color) => TextStyle(
      fontFamily: sans,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );

    return TextTheme(
      // Screen titles: large, slightly tightened serif.
      displaySmall: serifStyle(
        34,
        height: 40 / 34,
        letterSpacing: -0.02 * 34,
        color: colors.textPrimary,
      ),
      headlineSmall: serifStyle(24, height: 30 / 24, color: colors.textPrimary),
      titleLarge: serifStyle(20, height: 26 / 20, color: colors.textPrimary),
      titleMedium: style(16, _semibold, colors.textPrimary),
      bodyLarge: style(16, _regular, colors.textPrimary),
      bodyMedium: style(14, _regular, colors.textPrimary),
      bodySmall: style(13, _regular, colors.textSecondary),
      labelLarge: style(14, _medium, colors.textPrimary),
      labelMedium: style(12, _medium, colors.textSecondary),
      labelSmall: style(11, _regular, colors.textSecondary),
    );
  }
}
