import 'package:flutter/material.dart';

import 'app_color_tokens.dart';
import 'app_component_themes.dart';
import 'app_text_tokens.dart';

/// App chrome themes. Publication rendering colours (reader page themes) are
/// configured separately in the reader feature, per UI/UX spec §3.4 and §9.
abstract final class AppTheme {
  static final ThemeData light = _build(AppColorTokens.light, Brightness.light);
  static final ThemeData dark = _build(AppColorTokens.dark, Brightness.dark);

  static final Map<(Color, Color), ThemeData> _readingChrome = {};

  /// Theme for the reader's bars over a reading page with [page] and [text]
  /// colours, so the bars and the page read as one surface in every reading
  /// theme (UI/UX §7.3).
  static ThemeData readingChrome({required Color page, required Color text}) {
    return _readingChrome.putIfAbsent((page, text), () {
      final brightness = ThemeData.estimateBrightnessForColor(page);
      final base = brightness == Brightness.dark
          ? AppColorTokens.dark
          : AppColorTokens.light;
      return _build(
        base.copyWith(
          background: page,
          surface: page,
          surfaceElevated: page,
          textPrimary: text,
          textSecondary: text.withValues(alpha: 0.75),
          textTertiary: text.withValues(alpha: 0.6),
          border: text.withValues(alpha: 0.2),
          accent: text,
          onAccent: page,
        ),
        brightness,
      );
    });
  }

  static ThemeData _build(AppColorTokens colors, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.accent,
      onPrimary: colors.onAccent,
      secondary: colors.accent,
      onSecondary: colors.onAccent,
      error: colors.danger,
      onError: colors.onAccent,
      surface: colors.background,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      surfaceContainerLowest: colors.background,
      surfaceContainerLow: colors.surface,
      surfaceContainer: colors.surface,
      surfaceContainerHigh: colors.surfaceElevated,
      surfaceContainerHighest: colors.surfaceElevated,
      outline: colors.border,
      outlineVariant: colors.border,
      surfaceTint: Colors.transparent,
    );
    final text = AppTextTokens.textTheme(colors);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.background,
      textTheme: text,
      extensions: [colors],
      appBarTheme: AppComponentThemes.appBar(colors, text),
      navigationBarTheme: AppComponentThemes.navigationBar(colors, text),
      filledButtonTheme: AppComponentThemes.filledButton(colors),
      textButtonTheme: AppComponentThemes.textButton(colors),
      dividerTheme: AppComponentThemes.divider(colors),
      progressIndicatorTheme: AppComponentThemes.progressIndicator(colors),
      snackBarTheme: AppComponentThemes.snackBar(colors, text),
      dialogTheme: AppComponentThemes.dialog(colors, text),
      bottomSheetTheme: AppComponentThemes.bottomSheet(colors),
      sliderTheme: AppComponentThemes.slider(colors, text),
    );
  }
}
