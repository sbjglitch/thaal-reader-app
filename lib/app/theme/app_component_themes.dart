import 'package:flutter/material.dart';

import 'app_color_tokens.dart';
import 'app_radius_tokens.dart';

/// Component themes styled from tokens. The spec prefers surface contrast and
/// subtle borders over elevation, so shadows and tints are disabled.
abstract final class AppComponentThemes {
  static AppBarThemeData appBar(AppColorTokens colors, TextTheme text) {
    return AppBarThemeData(
      backgroundColor: colors.background,
      foregroundColor: colors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: text.headlineSmall,
    );
  }

  /// Paper-white bar; the selected tab sits on a soft terracotta pill.
  /// Labels and icons stay in ink so every tab reads clearly.
  static NavigationBarThemeData navigationBar(
    AppColorTokens colors,
    TextTheme text,
  ) {
    return NavigationBarThemeData(
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 72,
      indicatorColor: colors.accentWarm.withValues(alpha: 0.22),
      indicatorShape: const StadiumBorder(),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelMedium?.copyWith(
          color: colors.textPrimary,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
      iconTheme: WidgetStatePropertyAll(
        IconThemeData(color: colors.textPrimary, size: 22),
      ),
    );
  }

  static FilledButtonThemeData filledButton(AppColorTokens colors) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: colors.accent,
        foregroundColor: colors.onAccent,
        minimumSize: const Size(64, 48),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mediumAll),
      ),
    );
  }

  static TextButtonThemeData textButton(AppColorTokens colors) {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colors.textPrimary,
        minimumSize: const Size(48, 48),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.mediumAll),
      ),
    );
  }

  static DividerThemeData divider(AppColorTokens colors) {
    return DividerThemeData(color: colors.border, thickness: 1, space: 1);
  }

  static ProgressIndicatorThemeData progressIndicator(AppColorTokens colors) {
    return ProgressIndicatorThemeData(
      color: colors.accent,
      linearTrackColor: colors.border,
    );
  }

  static SnackBarThemeData snackBar(AppColorTokens colors, TextTheme text) {
    return SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: colors.textPrimary,
      contentTextStyle: text.bodyMedium?.copyWith(color: colors.background),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.mediumAll),
    );
  }

  static DialogThemeData dialog(AppColorTokens colors, TextTheme text) {
    return DialogThemeData(
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.largeAll),
      titleTextStyle: text.titleMedium,
      contentTextStyle: text.bodyMedium,
    );
  }

  static BottomSheetThemeData bottomSheet(AppColorTokens colors) {
    return BottomSheetThemeData(
      backgroundColor: colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.large),
        ),
      ),
    );
  }

  /// Sliders: a solid accent track and a clearly visible inactive track, so
  /// the position reads on every surface.
  static SliderThemeData slider(AppColorTokens colors, TextTheme text) {
    return SliderThemeData(
      activeTrackColor: colors.accent,
      inactiveTrackColor: colors.textTertiary.withValues(alpha: 0.35),
      thumbColor: colors.accent,
      overlayColor: colors.accent.withValues(alpha: 0.12),
      activeTickMarkColor: colors.onAccent.withValues(alpha: 0.6),
      inactiveTickMarkColor: colors.textTertiary,
      valueIndicatorColor: colors.accent,
      valueIndicatorTextStyle: text.labelLarge?.copyWith(
        color: colors.onAccent,
      ),
    );
  }
}
