import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
// google_fonts still speaks flutter's own (deprecated) Material TextTheme.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as fm show TextTheme;
import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:tvc_core/tvc_core.dart' show TvcPalette, tvcTheme;
import 'palette.dart';

// TVC readable-type rule: no UI text under 16px.
TextStyle? _min16(TextStyle? s) =>
    s?.copyWith(fontSize: (s.fontSize ?? 16) < 16 ? 16 : s.fontSize);

TextTheme _dmSans(TextTheme base) {
  final g = GoogleFonts.dmSansTextTheme(fm.TextTheme(
    displayLarge: base.displayLarge,
    displayMedium: base.displayMedium,
    displaySmall: base.displaySmall,
    headlineLarge: base.headlineLarge,
    headlineMedium: base.headlineMedium,
    headlineSmall: base.headlineSmall,
    titleLarge: base.titleLarge,
    titleMedium: base.titleMedium,
    titleSmall: base.titleSmall,
    bodyLarge: base.bodyLarge,
    bodyMedium: base.bodyMedium,
    bodySmall: base.bodySmall,
    labelLarge: base.labelLarge,
    labelMedium: base.labelMedium,
    labelSmall: base.labelSmall,
  ));
  return TextTheme(
    displayLarge: _min16(g.displayLarge),
    displayMedium: _min16(g.displayMedium),
    displaySmall: _min16(g.displaySmall),
    headlineLarge: _min16(g.headlineLarge),
    headlineMedium: _min16(g.headlineMedium),
    headlineSmall: _min16(g.headlineSmall),
    titleLarge: _min16(g.titleLarge),
    titleMedium: _min16(g.titleMedium),
    titleSmall: _min16(g.titleSmall),
    bodyLarge: _min16(g.bodyLarge),
    bodyMedium: _min16(g.bodyMedium),
    bodySmall: _min16(g.bodySmall),
    labelLarge: _min16(g.labelLarge),
    labelMedium: _min16(g.labelMedium),
    labelSmall: _min16(g.labelSmall),
  );
}

class AppTheme {
  // ── Dark Palette ─────────────────────────────────────────
  static const Color bg         = Color(0xFF0F1115);
  static const Color surface    = Color(0xFF171A21);
  static const Color surfaceAlt = Color(0xFF1E222B);

  static const Color border     = Color(0xFF2B313D);
  static const Color divider    = Color(0xFF232833);

  static const Color textPrimary   = Color(0xFFF5F7FA);
  static const Color textSecondary = Color(0xFFB0B7C3);
  static const Color textMuted     = Color(0xFF8A93A3);

  static const Color accent    = Color(0xFF7C9EFF);
  // Solid button fill: white text on it is 4.97:1 (WCAG AA).
  static const Color buttonFill = Color(0xFF3B66E6);

  static const Color positive   = Color(0xFF7EE2A8);
  static const Color negative   = Color(0xFFFF9B9B);

  static const Color positiveBg = Color(0x1A7EE2A8);
  static const Color negativeBg = Color(0x1AFF9B9B);

  // ── Shadows ──────────────────────────────────────────────
  static const List<BoxShadow> paperShadow = [
    BoxShadow(
      color: Color(0x22000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> navShadow = [
    BoxShadow(
      color: Color(0x44000000),
      blurRadius: 20,
      offset: Offset(0, -4),
    ),
  ];

  // ── TextStyles ───────────────────────────────────────────
  static TextStyle get displayLarge => GoogleFonts.dmSans(
        fontSize: 44,
        fontWeight: FontWeight.w700,
        letterSpacing: -2,
        color: textPrimary,
      );

  static TextStyle get headingLarge => GoogleFonts.dmSans(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: textPrimary,
      );

  static TextStyle get headingMedium => GoogleFonts.dmSans(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textPrimary,
      );

  static TextStyle get bodyLarge => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: textPrimary,
      );

  static TextStyle get bodyMedium => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: textSecondary,
      );

  static TextStyle get labelSmall => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: textMuted,
      );

  static TextStyle get sectionTitle => GoogleFonts.dmSans(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: textMuted,
      );

  // ── Theme ────────────────────────────────────────────────
  static ThemeData get dark => _tvc(_darkBase, settleUpDark);
  static ThemeData get light => _tvc(_lightBase, settleUpLight);

  // Legacy per-app theme + the tvc_core tokens, motion and sheet theme the shared widgets read.
  static ThemeData _tvc(ThemeData base, TvcPalette p) {
    final t = tvcTheme(p);
    return base.copyWith(
      extensions: t.extensions.values,
      pageTransitionsTheme: t.pageTransitionsTheme,
      navigationBarTheme: t.navigationBarTheme,
      floatingActionButtonTheme: t.floatingActionButtonTheme,
    );
  }

  static ThemeData get _darkBase => ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,

        colorScheme: const ColorScheme.dark(
          surface: surface,
          primary: accent,
          secondary: accent,
          onPrimary: Colors.white,
          onSurface: textPrimary,
          outline: border,
          outlineVariant: border,
        ),

        textTheme: _dmSans(ThemeData.dark().textTheme),

        appBarTheme: AppBarTheme(
          backgroundColor: bg,
          elevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: textSecondary),
          titleTextStyle: headingLarge,
        ),

        bottomNavigationBarTheme:
            const BottomNavigationBarThemeData(
          backgroundColor: bg,
          selectedItemColor: accent,
          unselectedItemColor: textMuted,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
        ),

        dividerTheme: const DividerThemeData(
          color: divider,
          thickness: 1,
        ),

        cardTheme: CardThemeData(
          color: surface,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surfaceAlt,

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: border),
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: border),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: accent,
              width: 1.4,
            ),
          ),

          hintStyle: bodyMedium.copyWith(
            color: textMuted,
          ),

          labelStyle: bodyMedium,
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: buttonFill,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),

            textStyle: GoogleFonts.dmSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),

            elevation: 0,
          ),
        ),

        // Onboarding Next / Get started (FilledButton) and Skip (TextButton): >= 48 px touch targets.
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: buttonFill,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            visualDensity: VisualDensity.standard, // web default (compact) would cut 8 px
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),

        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.iOS:
                CupertinoPageTransitionsBuilder(),
            TargetPlatform.android:
                FadeUpwardsPageTransitionsBuilder(),
          },
        ),
      );

  // ── Light Palette ────────────────────────────────────────
  static const Color bgLight         = Color(0xFFF6F8FC);
  static const Color surfaceLight    = Color(0xFFFFFFFF);
  static const Color surfaceAltLight = Color(0xFFF1F4F9);

  static const Color borderLight     = Color(0xFFE3E8EF);
  static const Color dividerLight    = Color(0xFFE9EDF3);

  static const Color textPrimaryLight   = Color(0xFF111827);
  static const Color textSecondaryLight = Color(0xFF4B5563);
  static const Color textMutedLight     = Color(0xFF6B7280);

  static const Color accentLight    = Color(0xFF4F7CFF);

  static const Color positiveLight   = Color(0xFF15803D);
  static const Color negativeLight   = Color(0xFFDC2626);

  static const Color positiveBgLight = Color(0x1415803D);
  static const Color negativeBgLight = Color(0x14DC2626);

  // ── Light Shadows ────────────────────────────────────────
  static const List<BoxShadow> paperShadowLight = [
    BoxShadow(
      color: Color(0x12000000),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  static const List<BoxShadow> navShadowLight = [
    BoxShadow(
      color: Color(0x14000000),
      blurRadius: 20,
      offset: Offset(0, -4),
    ),
  ];

  // ── Light Theme ──────────────────────────────────────────
  static ThemeData get _lightBase => ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: bgLight,

        colorScheme: const ColorScheme.light(
          surface: surfaceLight,
          primary: accentLight,
          secondary: accentLight,
          onPrimary: Colors.white,
          onSurface: textPrimaryLight,
          outline: borderLight,
          outlineVariant: borderLight,
        ),

        textTheme: _dmSans(ThemeData.light().textTheme),

        appBarTheme: AppBarTheme(
          backgroundColor: bgLight,
          elevation: 0,
          centerTitle: false,

          iconTheme: const IconThemeData(
            color: textSecondaryLight,
          ),

          titleTextStyle: headingLarge.copyWith(
            color: textPrimaryLight,
          ),
        ),

        bottomNavigationBarTheme:
            const BottomNavigationBarThemeData(
          backgroundColor: bgLight,
          selectedItemColor: accentLight,
          unselectedItemColor: textMutedLight,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
        ),

        dividerTheme: const DividerThemeData(
          color: dividerLight,
          thickness: 1,
        ),

        cardTheme: CardThemeData(
          color: surfaceLight,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surfaceAltLight,

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: borderLight,
            ),
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: borderLight,
            ),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: accentLight,
              width: 1.4,
            ),
          ),

          hintStyle: bodyMedium.copyWith(
            color: textMutedLight,
          ),

          labelStyle: bodyMedium.copyWith(
            color: textSecondaryLight,
          ),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: buttonFill,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(50),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),

            textStyle: GoogleFonts.dmSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),

            elevation: 0,
          ),
        ),

        // Onboarding Next / Get started (FilledButton) and Skip (TextButton): >= 48 px touch targets.
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: buttonFill,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(48),
            visualDensity: VisualDensity.standard, // web default (compact) would cut 8 px
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.padded,
          ),
        ),

        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.iOS:
                CupertinoPageTransitionsBuilder(),
            TargetPlatform.android:
                FadeUpwardsPageTransitionsBuilder(),
          },
        ),
      );
}
