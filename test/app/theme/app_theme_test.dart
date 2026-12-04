import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:thaal/app/theme/app_color_tokens.dart';
import 'package:thaal/app/theme/app_text_tokens.dart';
import 'package:thaal/app/theme/app_theme.dart';

void main() {
  test('light tokens match the UI/UX specification', () {
    const c = AppColorTokens.light;
    expect(c.background, const Color(0xFFF8F4EB));
    expect(c.textPrimary, const Color(0xFF2A211D));
    expect(c.border, const Color(0xFFD7D0C2));
    expect(c.accent, const Color(0xFF2A211D));
    expect(c.accentWarm, const Color(0xFFCB795E));
    expect(c.danger, const Color(0xFFA8372F));
  });

  test('dark tokens match the UI/UX specification', () {
    const c = AppColorTokens.dark;
    expect(c.background, const Color(0xFF1A1512));
    expect(c.textPrimary, const Color(0xFFF4EBDD));
    expect(c.border, const Color(0xFF3D352F));
    expect(c.accent, const Color(0xFFF4EBDD));
    expect(c.accentWarm, const Color(0xFFD98B70));
    expect(c.danger, const Color(0xFFEE8C80));
  });

  for (final (name, theme, tokens) in [
    ('light', AppTheme.light, AppColorTokens.light),
    ('dark', AppTheme.dark, AppColorTokens.dark),
  ]) {
    test('$name theme maps tokens onto ThemeData', () {
      expect(theme.extension<AppColorTokens>(), same(tokens));
      expect(theme.colorScheme.primary, tokens.accent);
      expect(theme.colorScheme.surface, tokens.background);
      expect(theme.colorScheme.onSurface, tokens.textPrimary);
      expect(theme.colorScheme.error, tokens.danger);
      expect(theme.scaffoldBackgroundColor, tokens.background);
      expect(theme.dividerTheme.color, tokens.border);
    });

    test('$name theme uses the specified type scale', () {
      final text = theme.textTheme;
      expect(text.displaySmall?.fontSize, 34);
      expect(text.headlineSmall?.fontSize, 24);
      expect(text.titleLarge?.fontSize, 20);
      expect(text.titleMedium?.fontSize, 16);
      expect(text.bodyMedium?.fontSize, 14);
      expect(text.bodySmall?.fontSize, 13);
      expect(text.labelMedium?.fontSize, 12);
      expect(text.titleMedium?.fontWeight, FontWeight.w600);
    });

    test('$name theme sets titles in Fraunces and the rest in Inter', () {
      final text = theme.textTheme;
      for (final style in [
        text.displaySmall,
        text.headlineSmall,
        text.titleLarge,
      ]) {
        expect(style?.fontFamily, AppTextTokens.serif);
        // Fraunces' optical size follows the font size.
        expect(style?.fontVariations, [
          FontVariation('opsz', style!.fontSize!),
        ]);
      }
      for (final style in [
        text.titleMedium,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
      ]) {
        expect(style?.fontFamily, AppTextTokens.sans);
      }
    });
  }
}
