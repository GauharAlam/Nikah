import 'package:flutter/material.dart';

/// Nikah design tokens: the green palette (#F4FFF7, #298F06, #000000,
/// #CBEFA3, #FFFFFF), with deeper and lighter shades of the green for dark
/// surfaces and soft fills. The names are older than the palette: [night] and
/// [midnight] are deep greens, [gold] the light green #CBEFA3, [rose] the green.
///
/// All screens read colors from this file instead of hardcoding hex values.
/// [paper] is the warm app background, [brand] the midnight blue of primary
/// actions, [gold] the metallic accent of the logo, [rose] the terracotta of
/// proposals and hearts, and the [slate] scale is the neutral companion.
class AppTheme {
  AppTheme._();

  // ─── Brand: Midnight ───────────────────────────────────────────────────────
  /// Deepest midnight — dark hero and card backgrounds.
  static const Color night = Color(0xFF0B2E04);

  /// Midnight — elevated dark surfaces.
  static const Color midnight = Color(0xFF155A04);

  /// Primary brand blue — buttons, active states, links.
  static const Color brand = Color(0xFF298F06);

  /// Pale moonlight — icons and text on dark surfaces.
  static const Color moonlight = Color(0xFFCBEFA3);

  /// Mist — secondary blue fills and borders.
  static const Color mist = Color(0xFFB2E089);

  /// The lightest brand tint — selected rows, soft panels.
  static const Color brandSoft = Color(0xFFE6F8D6);

  // ─── Accent: Terracotta ────────────────────────────────────────────────────
  /// Proposals, hearts and warm highlights.
  static const Color rose = Color(0xFF298F06);

  /// Soft terracotta wash behind [rose].
  static const Color roseSoft = Color(0xFFE6F8D6);

  // ─── Accent: Gold (the logo) ───────────────────────────────────────────────
  /// Champagne — badge pills, light gold surfaces.
  static const Color gold = Color(0xFFCBEFA3);

  /// Metallic gold — borders, ratings, highlights on midnight.
  static const Color goldAccent = Color(0xFF4FAE1E);

  /// Deep bronze — text on gold surfaces.
  static const Color goldDeep = Color(0xFF1E6A04);

  /// Ink on gold — high-contrast gold text.
  static const Color goldInk = Color(0xFF0B2E04);

  // ─── Neutrals: warm paper ─────────────────────────────────────────────────
  /// Pure white cards.
  static const Color ivory = Color(0xFFFFFFFF);

  /// Warm ivory — premium and marketing surfaces.
  static const Color ivoryWarm = Color(0xFFEAF9E1);

  /// Warm paper app background.
  static const Color paper = Color(0xFFF4FFF7);

  /// Deeper cream for framed areas on [paper].
  static const Color cream = Color(0xFFDDF3CC);

  /// Midnight ink for text and dark chips.
  static const Color ink = Color(0xFF000000);

  /// Muted gray for outlines and neutral icons.
  static const Color outline = Color(0xFF6E7A6E);

  // ─── Neutral slate scale (secondary text, borders, fills) ──────────────────
  static const Color slate900 = Color(0xFF000000);
  static const Color slate800 = Color(0xFF1B211B);
  static const Color slate700 = Color(0xFF343C34);
  static const Color slate600 = Color(0xFF4E574E);
  static const Color slate500 = Color(0xFF6B746B);
  static const Color slate400 = Color(0xFF9AA49A);
  static const Color slate300 = Color(0xFFCDD9CD);
  static const Color slate200 = Color(0xFFDDEBDF);
  static const Color slate100 = Color(0xFFEBF5EC);

  // ─── Status ────────────────────────────────────────────────────────────────
  static const Color success = Color(0xFF298F06);
  static const Color successBg = Color(0xFFE6F8D6);
  static const Color warning = Color(0xFF9A6A00);
  static const Color warningBg = Color(0xFFFCF3E0);
  static const Color danger = Color(0xFFD64545);
  static const Color dangerBg = Color(0xFFFBEBEB);
  static const Color info = Color(0xFF2F4AA8);
  static const Color infoBg = Color(0xFFE8ECFA);

  // ─── Compatibility aliases (older screens) ────────────────────────────────
  static const Color primary = night;
  static const Color primaryContainer = midnight;
  static const Color secondary = brand;
  static const Color secondaryContainer = moonlight;
  static const Color surfaceIvory = ivory;
  static const Color surfaceWarm = ivoryWarm;
  static const Color background = paper;
  static const Color onSurface = ink;
  static const Color goldLight = gold;

  /// Night-sky wash behind hero, deck and header areas.
  static const LinearGradient brandWash = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF061C02), night, midnight],
  );

  /// Bottom fade used on profile photos so overlays stay legible.
  static const LinearGradient deckPhotoScrim = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    stops: [0, 0.45, 0.75],
    colors: [Color(0xF20B2E04), Color(0x800B2E04), Color(0x000B2E04)],
  );

  /// The display serif, for names and page titles. Latin only: other scripts
  /// fall back to the system font, which reads fine at these sizes.
  static const String displayFamily = 'DMSerifDisplay';

  /// A heading in the display serif.
  static TextStyle serif(double size, {Color color = ink, double? height, double? letterSpacing}) {
    return TextStyle(
      fontFamily: displayFamily,
      fontSize: size,
      fontWeight: FontWeight.w400,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  static const String fontFamily = 'PlusJakartaSans';

  static TextStyle ts(
    double size,
    FontWeight weight, {
    Color color = ink,
    double? height,
    double? letterSpacing,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  // Frequently reused styles.
  static final TextStyle h1 = serif(30, color: slate900, height: 1.15);
  static final TextStyle h2 = serif(24, color: slate900, height: 1.2);
  static final TextStyle h3 = ts(18, FontWeight.w700, color: slate900, height: 1.3);
  static final TextStyle bodyLarge = ts(16, FontWeight.w500, color: slate700, height: 1.4);
  static final TextStyle body = ts(14.5, FontWeight.w500, color: slate700, height: 1.45);
  static final TextStyle bodySmall = ts(13, FontWeight.w500, color: slate500, height: 1.45);
  static final TextStyle caption = ts(12, FontWeight.w600, color: slate500);
  static final TextStyle overline = ts(
    11,
    FontWeight.w700,
    color: slate500,
    letterSpacing: 1.4,
  );

  static ThemeData get lightTheme {
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: paper,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: brand,
        onPrimary: Colors.white,
        primaryContainer: midnight,
        onPrimaryContainer: moonlight,
        secondary: goldAccent,
        onSecondary: goldInk,
        secondaryContainer: brandSoft,
        onSecondaryContainer: night,
        surface: ivory,
        onSurface: ink,
        error: danger,
        onError: Colors.white,
      ),
    );

    return base.copyWith(
      textTheme: base.textTheme.copyWith(
        titleLarge: h2,
        titleMedium: h3,
        bodyLarge: bodyLarge,
        bodyMedium: body,
        bodySmall: bodySmall,
        labelSmall: caption,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontFamily: displayFamily,
          color: slate900,
          fontSize: 21,
          fontWeight: FontWeight.w400,
        ),
        iconTheme: IconThemeData(color: slate800),
      ),
      // Bottom nav: active item is near-black ink, inactive gray.
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Colors.white,
        selectedItemColor: ink,
        unselectedItemColor: slate400,
        type: BottomNavigationBarType.fixed,
        elevation: 8,
        selectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
        unselectedLabelStyle: TextStyle(
          fontFamily: fontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w500,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: slate200),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: slate200),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: brand, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: danger, width: 1.6),
        ),
        hintStyle: TextStyle(fontFamily: fontFamily, color: slate400),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          disabledBackgroundColor: slate300,
          disabledForegroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
          shape: const StadiumBorder(),
          textStyle: ts(15, FontWeight.w700, color: Colors.white, letterSpacing: 0.2),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          side: const BorderSide(color: slate300),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: const StadiumBorder(),
          textStyle: ts(14, FontWeight.w700, color: ink),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: brand,
          textStyle: ts(14, FontWeight.w700),
        ),
      ),
      // Off: a dark knob on a pale, outlined track, so it reads as a switch
      // (the knob used to match the track and vanish). On: white on brand.
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return states.contains(WidgetState.disabled) ? slate300 : slate500;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return states.contains(WidgetState.disabled) ? brand.withValues(alpha: 0.4) : brand;
          }
          return slate100;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return states.contains(WidgetState.disabled) ? slate200 : slate400;
        }),
        trackOutlineWidth: WidgetStateProperty.all(1.6),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? brand : Colors.white,
        ),
        checkColor: WidgetStateProperty.all(Colors.white),
        side: const BorderSide(color: slate300),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? brand : slate300,
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: brand,
        thumbColor: brand,
        overlayColor: Color(0x22298F06),
        inactiveTrackColor: slate200,
        trackHeight: 4,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: slate100,
        side: const BorderSide(color: slate200),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        labelStyle: ts(12.5, FontWeight.w600, color: slate700),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: night,
        contentTextStyle: TextStyle(
          fontFamily: fontFamily,
          color: Colors.white,
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: serif(21, color: slate900),
        contentTextStyle: ts(14, FontWeight.w500, color: slate600, height: 1.5),
      ),
      dividerTheme: const DividerThemeData(color: slate200, thickness: 1, space: 1),
      shadowColor: ink.withValues(alpha: 0.06),
    );
  }
}
