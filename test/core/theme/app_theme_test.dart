import 'package:flutter_test/flutter_test.dart';
import 'package:lapse/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('headlines keep the Japanese fallback, as Archivo has none', () {
    final style = AppTheme.dark.textTheme.titleLarge!.merge(AppTheme.headline);
    expect(style.fontFamily, 'Archivo');
    expect(style.fontWeight, FontWeight.w800);
    expect(style.fontFamilyFallback, contains('Hiragino Sans'));
  });

  test('every text style asks for Japanese kanji shapes', () {
    final t = AppTheme.dark.textTheme;
    final styles = [
      t.displayLarge,
      t.displayMedium,
      t.displaySmall,
      t.headlineLarge,
      t.headlineMedium,
      t.headlineSmall,
      t.titleLarge,
      t.titleMedium,
      t.titleSmall,
      t.bodyLarge,
      t.bodyMedium,
      t.bodySmall,
      t.labelLarge,
      t.labelMedium,
      t.labelSmall,
    ];
    for (final style in styles) {
      expect(style!.locale, const Locale('ja'), reason: '$style');
      expect(
        style.fontFamilyFallback,
        contains('Hiragino Sans'),
        reason: '$style',
      );
    }
  });
}
