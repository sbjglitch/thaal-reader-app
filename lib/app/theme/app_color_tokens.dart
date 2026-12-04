import 'package:flutter/material.dart';

/// Semantic colour tokens from docs/UI_UX_SPECIFICATION.md §3.3.
///
/// Most tokens are also mapped onto [ColorScheme] in `app_theme.dart`; this
/// extension exists for tokens Flutter's scheme has no slot for (tertiary
/// text, success, warning) and so widgets can read tokens by their spec name.
@immutable
class AppColorTokens extends ThemeExtension<AppColorTokens> {
  const AppColorTokens({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.border,
    required this.accent,
    required this.onAccent,
    required this.accentWarm,
    required this.success,
    required this.warning,
    required this.danger,
  });

  /// Warm paper: cream page, dark-brown ink, terracotta for progress and
  /// the selected tab.
  static const light = AppColorTokens(
    background: Color(0xFFF8F4EB),
    surface: Color(0xFFEFEAE0),
    surfaceElevated: Color(0xFFFFFCF6),
    textPrimary: Color(0xFF2A211D),
    textSecondary: Color(0xFF6E665D),
    textTertiary: Color(0xFF7D746A),
    border: Color(0xFFD7D0C2),
    accent: Color(0xFF2A211D),
    onAccent: Color(0xFFF8F4EB),
    accentWarm: Color(0xFFCB795E),
    success: Color(0xFF2F7350),
    warning: Color(0xFF8C5A14),
    danger: Color(0xFFA8372F),
  );

  /// The same paper at night: warm near-black with cream text.
  static const dark = AppColorTokens(
    background: Color(0xFF1A1512),
    surface: Color(0xFF241E1A),
    surfaceElevated: Color(0xFF2C2520),
    textPrimary: Color(0xFFF4EBDD),
    textSecondary: Color(0xFFB9AE9F),
    textTertiary: Color(0xFF958A7D),
    border: Color(0xFF3D352F),
    accent: Color(0xFFF4EBDD),
    onAccent: Color(0xFF2A211D),
    accentWarm: Color(0xFFD98B70),
    success: Color(0xFF7CC79E),
    warning: Color(0xFFE5B868),
    danger: Color(0xFFEE8C80),
  );

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color border;
  final Color accent;
  final Color onAccent;

  /// Progress bars and the selected tab's pill. Decorative: never the only
  /// carrier of meaning, and not used for text.
  final Color accentWarm;
  final Color success;
  final Color warning;
  final Color danger;

  @override
  AppColorTokens copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? border,
    Color? accent,
    Color? onAccent,
    Color? accentWarm,
    Color? success,
    Color? warning,
    Color? danger,
  }) {
    return AppColorTokens(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      border: border ?? this.border,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentWarm: accentWarm ?? this.accentWarm,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
    );
  }

  @override
  AppColorTokens lerp(AppColorTokens? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColorTokens(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceElevated: mix(surfaceElevated, other.surfaceElevated),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      textTertiary: mix(textTertiary, other.textTertiary),
      border: mix(border, other.border),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      accentWarm: mix(accentWarm, other.accentWarm),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      danger: mix(danger, other.danger),
    );
  }
}

extension AppColorTokensContext on BuildContext {
  /// The colour tokens of the nearest [Theme]. Both app themes register them.
  AppColorTokens get colorTokens => Theme.of(this).extension<AppColorTokens>()!;
}
