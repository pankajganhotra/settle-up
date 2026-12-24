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

TextTheme _inter(TextTheme base) {
  final g = GoogleFonts.interTextTheme(fm.TextTheme(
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
  // Brightness-aware colours: set by SettleUpApp's builder, screens rebuild on change.
  static bool isDark = true;
  static Color get onAccent => isDark ? const Color(0xFF111111) : Colors.white;
  static Color get bg => isDark ? bgDark : bgLight;
  static Color get surface => isDark ? surfaceDark : surfaceLight;
  static Color get surfaceAlt => isDark ? surfaceAltDark : surfaceAltLight;
  static Color get border => isDark ? borderDark : borderLight;
  static Color get divider => isDark ? dividerDark : dividerLight;
  static Color get textPrimary => isDark ? textPrimaryDark : textPrimaryLight;
  static Color get textSecondary => isDark ? textSecondaryDark : textSecondaryLight;
  static Color get textMuted => isDark ? textMutedDark : textMutedLight;
  static Color get accent => isDark ? accentDark : accentLight;
  static Color get positive => isDark ? positiveDark : positiveLight;
  static Color get negative => isDark ? negativeDark : negativeLight;
  static Color get positiveBg => isDark ? positiveBgDark : positiveBgLight;
  static Color get negativeBg => isDark ? negativeBgDark : negativeBgLight;

  // ── Dark Palette ─────────────────────────────────────────
  static const Color bgDark         = Color(0xFF0B0E15);
  static const Color surfaceDark    = Color(0xFF0B0E15);
  static const Color surfaceAltDark = Color(0xFF1A202C);

  static const Color borderDark     = Color(0xFF232A38);
  static const Color dividerDark    = Color(0xFF232A38);

  static const Color textPrimaryDark   = Color(0xFFF3F5FA);
  static const Color textSecondaryDark = Color(0xFFA9B1C0);
  static const Color textMutedDark     = Color(0xFFA9B1C0);

  static const Color accentDark    = Color(0xFF7C9EFF);
  // Solid button fill: white text on it is 4.97:1 (WCAG AA).
  static const Color buttonFill = Color(0xFF3B66E6);

  static const Color positiveDark   = Color(0xFF7EE2A8);
  static const Color negativeDark   = Color(0xFFFF9EB3);

  static const Color positiveBgDark = Color(0x1A7EE2A8);
  static const Color negativeBgDark = Color(0x1AFF9B9B);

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
  static TextStyle get displayLarge => GoogleFonts.bricolageGrotesque(
        fontSize: 44,
        fontWeight: FontWeight.w700,
        letterSpacing: -2,
        color: textPrimary,
      );

  static TextStyle get headingLarge => GoogleFonts.bricolageGrotesque(
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        color: textPrimary,
      );

  static TextStyle get headingMedium => GoogleFonts.bricolageGrotesque(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: textPrimary,
      );

  static TextStyle get bodyLarge => GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        color: textPrimary,
      );

  static TextStyle get bodyMedium => GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: textSecondary,
      );

  static TextStyle get labelSmall => GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
        color: textMuted,
      );

  static TextStyle get sectionTitle => GoogleFonts.inter(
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
        scaffoldBackgroundColor: bgDark,

        colorScheme: const ColorScheme.dark(
          surface: surfaceDark,
          primary: accentDark,
          secondary: accentDark,
          onPrimary: Color(0xFF0B1F5C),
          onSurface: textPrimaryDark,
          outline: borderDark,
          outlineVariant: borderDark,
        ),

        textTheme: _inter(ThemeData.dark().textTheme),

        appBarTheme: AppBarTheme(
          backgroundColor: bgDark,
          elevation: 0,
          centerTitle: false,
          iconTheme: const IconThemeData(color: textSecondaryDark),
          titleTextStyle: headingLarge.copyWith(color: textPrimaryDark),
        ),

        bottomNavigationBarTheme:
            const BottomNavigationBarThemeData(
          backgroundColor: bgDark,
          selectedItemColor: accentDark,
          unselectedItemColor: textMutedDark,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
        ),

        dividerTheme: const DividerThemeData(
          color: dividerDark,
          thickness: 1,
        ),

        cardTheme: CardThemeData(
          color: surfaceDark,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surfaceAltDark,

          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: borderDark),
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: borderDark),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: accentDark,
              width: 1.4,
            ),
          ),

          hintStyle: bodyMedium.copyWith(
            color: textMutedDark,
          ),

          labelStyle: bodyMedium.copyWith(color: textSecondaryDark),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: buttonFill,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),

            shape: const StadiumBorder(),

            textStyle: GoogleFonts.inter(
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
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            visualDensity: VisualDensity.standard, // web default (compact) would cut 8 px
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            visualDensity: VisualDensity.standard,
          ),
        ),
        chipTheme: const ChipThemeData(shape: StadiumBorder(), side: BorderSide.none),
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
  static const Color bgLight         = Color(0xFFF3F5FA);
  static const Color surfaceLight    = Color(0xFFF3F5FA);
  static const Color surfaceAltLight = Color(0xFFE6EAF3);

  static const Color borderLight     = Color(0xFFDCE1EB);
  static const Color dividerLight    = Color(0xFFDCE1EB);

  static const Color textPrimaryLight   = Color(0xFF111622);
  static const Color textSecondaryLight = Color(0xFF4C5566);
  static const Color textMutedLight     = Color(0xFF4C5566);

  static const Color accentLight    = Color(0xFF2F5BD8);

  static const Color positiveLight   = Color(0xFF17663F);
  static const Color negativeLight   = Color(0xFFA12F4B);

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

        textTheme: _inter(ThemeData.light().textTheme),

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
            minimumSize: const Size.fromHeight(52),

            shape: const StadiumBorder(),

            textStyle: GoogleFonts.inter(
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
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            visualDensity: VisualDensity.standard, // web default (compact) would cut 8 px
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            visualDensity: VisualDensity.standard,
          ),
        ),
        chipTheme: const ChipThemeData(shape: StadiumBorder(), side: BorderSide.none),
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
