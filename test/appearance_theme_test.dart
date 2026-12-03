import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ai_tools/theme/app_theme.dart';

void main() {
  setUp(() {
    AppTheme.setAccentColor(AppTheme.defaultPrimary);
  });

  tearDown(() {
    AppTheme.setAccentColor(AppTheme.defaultPrimary);
  });

  group('AppTheme Accent Color', () {
    test('Default accent color is Menta Neon (0xFF2EE59D)', () {
      expect(AppTheme.defaultPrimary, const Color(0xFF2EE59D));
      expect(AppTheme.primary, const Color(0xFF2EE59D));
      expect(AppTheme.textAccent, const Color(0xFF2EE59D));
    });

    test('presetAccentColors contains diverse modern palette', () {
      expect(AppTheme.presetAccentColors.isNotEmpty, isTrue);
      expect(AppTheme.presetAccentColors.length, greaterThanOrEqualTo(10));
      expect(
        AppTheme.presetAccentColors.any((c) => c.name.contains('Menta')),
        isTrue,
      );
      expect(
        AppTheme.presetAccentColors.any((c) => c.name.contains('Ciano')),
        isTrue,
      );
      expect(
        AppTheme.presetAccentColors.any((c) => c.name.contains('Azul')),
        isTrue,
      );
    });

    test('setAccentColor updates primary, onPrimary and notifier', () {
      const newColor = Color(0xFFFF4081); // Rosa Choque
      Color? notifiedColor;
      AppTheme.accentNotifier.addListener(() {
        notifiedColor = AppTheme.accentNotifier.value;
      });

      AppTheme.setAccentColor(newColor);

      expect(AppTheme.primary, newColor);
      expect(AppTheme.textAccent, newColor);
      expect(notifiedColor, newColor);
      expect(AppTheme.accentNotifier.value, newColor);
    });

    test('getDarkTheme generates ThemeData with accent color', () {
      const customAccent = Color(0xFF6366F1); // Índigo
      final theme = AppTheme.getDarkTheme(customAccent);

      expect(theme.colorScheme.primary, customAccent);
      expect(theme.brightness, Brightness.dark);
      expect(
        theme.filledButtonTheme.style?.backgroundColor?.resolve({}),
        customAccent,
      );
      expect(
        theme.textButtonTheme.style?.foregroundColor?.resolve({}),
        customAccent,
      );
    });
  });
}
