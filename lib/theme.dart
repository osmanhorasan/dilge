import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design system. Accent colors are fixed; neutrals + primary switch
/// per palette (theme packs) and brightness (light/dark).
class AppTheme {
  // ---- fixed accents ----
  static const green = Color(0xFF58CC02);
  static const greenDark = Color(0xFF3E9602);
  static const blue = Color(0xFF1CB0F6);
  static const purple = Color(0xFFCE82FF);
  static const orange = Color(0xFFFF9600);
  static const red = Color(0xFFFF4B4B);
  static const violet = Color(0xFF7B61FF);
  static const gold = Color(0xFFFFC800);

  // ---- neutrals (mutable; set by applyPalette) ----
  static Color bg = const Color(0xFF0E1621);
  static Color surface = const Color(0xFF16202B);
  static Color surfaceAlt = const Color(0xFF1D2935);
  static Color border = const Color(0xFF2A3A48);
  static Color textPrimary = const Color(0xFFF3F7FA);
  static Color textMuted = const Color(0xFF8FA3B0);

  /// Primary action color (themed).
  static Color primary = green;

  static const _darkNeutrals = (
    bg: Color(0xFF0E1621),
    surface: Color(0xFF16202B),
    surfaceAlt: Color(0xFF1D2935),
    border: Color(0xFF2A3A48),
    textPrimary: Color(0xFFF3F7FA),
    textMuted: Color(0xFF8FA3B0),
  );
  static const _lightNeutrals = (
    bg: Color(0xFFF4F7F9),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEDF2F5),
    border: Color(0xFFD9E2E8),
    textPrimary: Color(0xFF1B2A33),
    textMuted: Color(0xFF6B7F8C),
  );

  /// Gem-shop themes: id -> (name, primary color).
  static const themePacks = [
    ('Yeşil', green),
    ('Gece Moru', purple),
    ('Okyanus', blue),
    ('Altın', gold),
  ];

  static void applyPalette({required int themeId, required bool light}) {
    final n = light ? _lightNeutrals : _darkNeutrals;
    bg = n.bg;
    surface = n.surface;
    surfaceAlt = n.surfaceAlt;
    border = n.border;
    textPrimary = n.textPrimary;
    textMuted = n.textMuted;
    primary = themePacks[themeId.clamp(0, themePacks.length - 1)].$2;
  }

  static ThemeData get dark => themeFor(0, false);
  static ThemeData get light => themeFor(0, true);

  static ThemeData themeFor(int themeId, bool lightMode) {
    applyPalette(themeId: themeId, light: lightMode);
    final base = ThemeData(
        brightness: lightMode ? Brightness.light : Brightness.dark,
        useMaterial3: true);
    final text = GoogleFonts.nunitoTextTheme(base.textTheme);
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: (lightMode
              ? const ColorScheme.light()
              : const ColorScheme.dark())
          .copyWith(
        primary: primary,
        secondary: blue,
        surface: surface,
        error: red,
        onSurface: textPrimary,
      ),
      textTheme: text.apply(
          bodyColor: textPrimary, displayColor: textPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        titleTextStyle: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: textPrimary),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: border),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: surfaceAlt,
        selectedColor: primary.withValues(alpha: 0.25),
        side: BorderSide(color: border),
        labelStyle: TextStyle(color: textPrimary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: border)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: border)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: BorderSide(color: border, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: surfaceAlt,
          disabledForegroundColor: textMuted,
          textStyle:
              const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.3),
        ),
      ),
      listTileTheme: ListTileThemeData(
          textColor: textPrimary, iconColor: textMuted),
      dividerTheme: DividerThemeData(color: border),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: 0.2),
        labelTextStyle:
            const WidgetStatePropertyAll(TextStyle(fontSize: 12)),
      ),
      progressIndicatorTheme:
          ProgressIndicatorThemeData(color: primary),
      searchBarTheme: SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(surfaceAlt),
        hintStyle: WidgetStatePropertyAll(TextStyle(color: textMuted)),
        elevation: const WidgetStatePropertyAll(0),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: border))),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: surfaceAlt,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(24))),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? primary : surfaceAlt),
        trackOutlineColor:
            const WidgetStatePropertyAll(Colors.transparent),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16))),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
            color: surfaceAlt, borderRadius: BorderRadius.circular(8)),
        textStyle: TextStyle(color: textPrimary, fontSize: 12),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceAlt,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
