import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // ── Palette ──────────────────────────────────────────────
  static const Color bg         = Color(0xFF111111);
  static const Color surface    = Color(0xFF1A1A1A);
  static const Color surfaceAlt = Color(0xFF1E1E1E);
  static const Color border     = Color(0xFF2A2A2A);
  static const Color divider    = Color(0xFF1D1D1D);

  static const Color textPrimary   = Color(0xFFF0F0F0);
  static const Color textSecondary = Color(0xFFAAAAAA);
  static const Color textMuted     = Color(0xFF555555);

  static const Color accent    = Color(0xFFF0F0F0); // CTA / active
  static const Color positive  = Color(0xFFC8F0C8); // owed to you
  static const Color negative  = Color(0xFFF0C8C8); // you owe
  static const Color positiveBg = Color(0x14C8F0C8);
  static const Color negativeBg = Color(0x14F0C8C8);

  // ── TextStyles ───────────────────────────────────────────
  static TextStyle get displayLarge => GoogleFonts.dmSans(
    fontSize: 44, fontWeight: FontWeight.w700,
    letterSpacing: -2, color: textPrimary,
  );
  static TextStyle get headingLarge => GoogleFonts.dmSans(
    fontSize: 26, fontWeight: FontWeight.w700,
    letterSpacing: -0.5, color: textPrimary,
  );
  static TextStyle get headingMedium => GoogleFonts.dmSans(
    fontSize: 20, fontWeight: FontWeight.w700,
    letterSpacing: -0.3, color: textPrimary,
  );
  static TextStyle get bodyLarge => GoogleFonts.dmSans(
    fontSize: 15, fontWeight: FontWeight.w400, color: textPrimary,
  );
  static TextStyle get bodyMedium => GoogleFonts.dmSans(
    fontSize: 14, fontWeight: FontWeight.w400, color: textSecondary,
  );
  static TextStyle get labelSmall => GoogleFonts.dmSans(
    fontSize: 11, fontWeight: FontWeight.w500,
    letterSpacing: 0.08, color: textMuted,
  );
  static TextStyle get sectionTitle => GoogleFonts.dmSans(
    fontSize: 11, fontWeight: FontWeight.w600,
    letterSpacing: 0.08, color: textMuted,
  ).copyWith(letterSpacing: 0.1);

  // ── Theme ────────────────────────────────────────────────
  static ThemeData get dark => ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bg,
    colorScheme: const ColorScheme.dark(
      background: bg,
      surface: surface,
      primary: accent,
      secondary: accent,
      onPrimary: Color(0xFF111111),
      onBackground: textPrimary,
      onSurface: textPrimary,
    ),
    textTheme: GoogleFonts.dmSansTextTheme(ThemeData.dark().textTheme),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      elevation: 0,
      centerTitle: false,
      iconTheme: const IconThemeData(color: textSecondary),
      titleTextStyle: headingLarge,
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: bg,
      selectedItemColor: textPrimary,
      unselectedItemColor: textMuted,
      elevation: 0,
      type: BottomNavigationBarType.fixed,
    ),
    dividerTheme: const DividerThemeData(color: divider, thickness: 1),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surfaceAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF444444)),
      ),
      hintStyle: bodyMedium.copyWith(color: textMuted),
      labelStyle: bodyMedium,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: accent,
        foregroundColor: const Color(0xFF111111),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: GoogleFonts.dmSans(fontSize: 15, fontWeight: FontWeight.w600),
        elevation: 0,
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
  );
}
