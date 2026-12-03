import 'package:material_ui/material_ui.dart';

/// Opção de cor de destaque com nome legível e cor correspondente.
class AccentColorOption {
  final String name;
  final Color color;

  const AccentColorOption({required this.name, required this.color});
}

/// Design tokens e tema moderno e clean do AI Tools.
class AppTheme {
  AppTheme._();

  // Cores principais padrão
  static const defaultPrimary = Color(0xFF2EE59D); // Menta moderno
  static const defaultPrimaryContainer = Color(0xFF133827);
  static const defaultOnPrimary = Color(0xFF042114);

  // Cores de destaque dinâmicas
  static Color primary = defaultPrimary;
  static Color primaryContainer = defaultPrimaryContainer;
  static Color onPrimary = defaultOnPrimary;

  static final ValueNotifier<Color> accentNotifier =
      ValueNotifier<Color>(defaultPrimary);

  /// Paleta pré-definida de cores de destaque modernas.
  static const List<AccentColorOption> presetAccentColors = [
    AccentColorOption(name: 'Menta Neon (Padrão)', color: Color(0xFF2EE59D)),
    AccentColorOption(name: 'Ciano Elétrico', color: Color(0xFF00E5FF)),
    AccentColorOption(name: 'Azul Celeste', color: Color(0xFF38BDF8)),
    AccentColorOption(name: 'Índigo Royal', color: Color(0xFF6366F1)),
    AccentColorOption(name: 'Lavanda Vibrante', color: Color(0xFF9381FF)),
    AccentColorOption(name: 'Rosa Choque', color: Color(0xFFFF4081)),
    AccentColorOption(name: 'Coral Neon', color: Color(0xFFFF5376)),
    AccentColorOption(name: 'Laranja Sunset', color: Color(0xFFFF7A00)),
    AccentColorOption(name: 'Âmbar Quente', color: Color(0xFFFFB066)),
    AccentColorOption(name: 'Lima Energética', color: Color(0xFFA3E635)),
    AccentColorOption(name: 'Esmeralda', color: Color(0xFF10B981)),
    AccentColorOption(name: 'Púrpura Imperial', color: Color(0xFFA855F7)),
  ];

  /// Atualiza a cor de destaque do aplicativo e notifica os ouvintes.
  static void setAccentColor(Color color) {
    primary = color;
    final lum = color.computeLuminance();
    onPrimary = lum > 0.45 ? const Color(0xFF042114) : Colors.white;
    primaryContainer = Color.alphaBlend(
      color.withValues(alpha: 0.22),
      const Color(0xFF161B22),
    );
    accentNotifier.value = color;
  }

  // Fundo e superfícies (estilo dark moderno refinado)
  static const background = Color(0xFF10151A);
  static const surface = Color(0xFF151B21);
  static const surfaceCard = Color(0xFF1A2128);
  static const surfaceElevated = Color(0xFF222A32);
  static const border = Color(0xFF2A343D);
  static const borderSubtle = Color(0xFF222B33);

  // Acentos de categoria
  static Color get textAccent => primary; // Segue o destaque do aplicativo
  static const mediaAccent = Color(0xFF9381FF); // Lavanda vibrante
  static const audioAccent = Color(0xFFFFB066); // Âmbar quente
  static const codeAccent = Color(0xFF38BDF8); // Azul celeste / Dev
  static const studioAccent = Color(0xFFFFC837); // Dourado estúdio

  // Textos
  static const textPrimary = Color(0xFFF0F6FC);
  static const textSecondary = Color(0xFFAAB4BE);
  static const textMuted = Color(0xFF7C8994);

  // Bordas e Raios
  static const radiusSmall = 10.0;
  static const radiusMedium = 16.0;
  static const radiusLarge = 22.0;

  static ThemeData get darkTheme => getDarkTheme(primary);

  static ThemeData getDarkTheme([Color? accent]) {
    final activePrimary = accent ?? primary;
    final lum = activePrimary.computeLuminance();
    final activeOnPrimary =
        lum > 0.45 ? const Color(0xFF042114) : Colors.white;
    final activeContainer = Color.alphaBlend(
      activePrimary.withValues(alpha: 0.22),
      const Color(0xFF161B22),
    );

    final colorScheme = ColorScheme.dark(
      primary: activePrimary,
      onPrimary: activeOnPrimary,
      primaryContainer: activeContainer,
      surface: surface,
      onSurface: textPrimary,
      surfaceContainerHighest: surfaceElevated,
      outline: border,
      outlineVariant: borderSubtle,
      error: const Color(0xFFFF6B6B),
      onError: Colors.black,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      dividerColor: borderSubtle,
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 1,
      ),
      fontFamilyFallback: const ['Segoe UI', 'SF Pro Text', 'Roboto', 'Arial'],
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textPrimary, size: 22),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: const BorderSide(color: border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceCard,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: textMuted, fontSize: 14),
        labelStyle: const TextStyle(color: textSecondary, fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          borderSide: BorderSide(color: activePrimary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: activePrimary,
          foregroundColor: activeOnPrimary,
          minimumSize: const Size(48, 48),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: border),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: activePrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radiusSmall),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceElevated,
        selectedColor: activeContainer,
        side: const BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
        ),
        labelStyle: const TextStyle(
          color: textPrimary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: surfaceElevated,
        contentTextStyle:
            const TextStyle(color: textPrimary, fontSize: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMedium),
          side: const BorderSide(color: border),
        ),
      ),
    );
  }
}
