import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class NeuroColors {
  static const Color bg = Color(0xFF090D16);
  static const Color surface = Color(0xFF101726);
  static const Color surfaceElevated = Color(0xFF162033);
  static const Color border = Color(0xFF1E293B);
  static const Color borderHighlight = Color(0xFF334155);

  static const Color cyan = Color(0xFF00D8F5);
  static const Color indigo = Color(0xFF5B6CFF);
  static const Color emerald = Color(0xFF10B981);
  static const Color amber = Color(0xFFF59E0B);
  static const Color rose = Color(0xFFF43F5E);

  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // Light palette
  static const Color lightBg = Color(0xFFF4F7FB);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF475569);
}

class NeuroTheme {
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
      bodyColor: NeuroColors.textPrimary,
      displayColor: NeuroColors.textPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: NeuroColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: NeuroColors.cyan,
        secondary: NeuroColors.indigo,
        surface: NeuroColors.surface,
        error: NeuroColors.rose,
        onPrimary: Color(0xFF05131C),
        onSecondary: Colors.white,
        onSurface: NeuroColors.textPrimary,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: NeuroColors.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: NeuroColors.textPrimary,
          letterSpacing: -0.3,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: NeuroColors.surface,
        indicatorColor: NeuroColors.cyan.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? NeuroColors.cyan : NeuroColors.textMuted,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: NeuroColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: NeuroColors.border, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: NeuroColors.bg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NeuroColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NeuroColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NeuroColors.cyan, width: 1.5),
        ),
        hintStyle: const TextStyle(color: NeuroColors.textMuted),
      ),
      dividerTheme: const DividerThemeData(
        color: NeuroColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme).apply(
      bodyColor: NeuroColors.lightTextPrimary,
      displayColor: NeuroColors.lightTextPrimary,
    );

    return base.copyWith(
      scaffoldBackgroundColor: NeuroColors.lightBg,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF008BA3),
        secondary: NeuroColors.indigo,
        surface: NeuroColors.lightSurface,
        error: NeuroColors.rose,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: NeuroColors.lightTextPrimary,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: NeuroColors.lightBg,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: NeuroColors.lightTextPrimary,
          letterSpacing: -0.3,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NeuroColors.lightBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: NeuroColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF008BA3), width: 1.5),
        ),
      ),
    );
  }

  static TextStyle mono({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w600,
    Color color = NeuroColors.textPrimary,
    double letterSpacing = 0.5,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing,
    );
  }
}
