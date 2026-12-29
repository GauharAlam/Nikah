import 'package:flutter/material.dart';

/// Every colour, font and text style of the app, in one class.
///
/// **This is the only file with colour codes.** A page never writes one: it
/// takes a name from here, and most need no name at all, because buttons,
/// fields, switches, dialogs and bars already get their colours from
/// [lightTheme]. So a new palette is a change of this file alone.
///
/// The palette is teal and gold: teal ([brand], [night]) does the work, [gold]
/// is what shines on dark teal, and the warm red [rose] is only for proposals
/// and hearts. test/unit/theme_test.dart keeps the codes in here, and checks
/// that text on every surface is easy to read.
class AppTheme {
  AppTheme._();

  // ─── Brand: teal ──────────────────────────────────────────────────────────
  /// The very dark start of [brandWash].
  static const Color abyss = Color(0xFF042322);

  /// Deepest teal: dark cards, page titles, text on gold.
  static const Color night = Color(0xFF06302F);

  /// Dark teal: the second colour of dark cards.
  static const Color midnight = Color(0xFF12625D);

  /// Teal: buttons, active states, links. White reads well on it.
  static const Color brand = Color(0xFF0B6B65);

  /// A little lighter, only as the end of [brandGradient].
  static const Color brandBright = Color(0xFF148078);

  /// Pale teal: borders and quiet fills.
  static const Color mist = Color(0xFFA9D6CF);

  /// The lightest teal: selected rows, soft panels.
  static const Color brandSoft = Color(0xFFE3F3F0);

  // ─── Accent: gold ─────────────────────────────────────────────────────────
  // White on gold cannot be read. Text and icons on it are [goldInk].
  /// Light gold: pills and badges, and text on dark teal.
  static const Color gold = Color(0xFFF7CB73);

  /// The same light gold, for text and icons on dark teal.
  static const Color moonlight = gold;

  /// Deeper gold: the open tab, done steps, thin borders, small dots.
  static const Color goldAccent = Color(0xFFE3AC45);

  /// Teal text on [gold].
  static const Color goldDeep = Color(0xFF0B5550);

  /// The darkest text on [gold] and [goldAccent].
  static const Color goldInk = night;

  // ─── Accent: proposals ────────────────────────────────────────────────────
  /// Warm red: hearts, proposals, and the number on an icon. Nothing else.
  static const Color rose = Color(0xFFB9441F);

  /// Soft wash behind [rose].
  static const Color roseSoft = Color(0xFFFCEADF);

  // ─── Surfaces ─────────────────────────────────────────────────────────────
  /// Pure white cards.
  static const Color ivory = Color(0xFFFFFFFF);

  /// Warm cream: Premium and gold panels.
  static const Color ivoryWarm = Color(0xFFFDF5E3);

  /// App background.
  static const Color paper = Color(0xFFF7FBFA);

  /// Deeper tint for framed areas on [paper].
  static const Color cream = Color(0xFFE0F0EC);

  // ─── Text, borders and quiet fills ────────────────────────────────────────
  /// Almost black, for text and dark chips.
  static const Color ink = Color(0xFF0A1F1E);

  /// Outlines and neutral icons.
  static const Color outline = Color(0xFF667674);

  static const Color slate900 = ink;
  static const Color slate800 = Color(0xFF1A302F);
  static const Color slate700 = Color(0xFF334846);
  static const Color slate600 = Color(0xFF4C605E);
  static const Color slate500 = Color(0xFF5E706E);
  static const Color slate400 = Color(0xFF98A6A4);
  static const Color slate300 = Color(0xFFCAD6D4);
  static const Color slate200 = Color(0xFFDCE6E4);
  static const Color slate100 = Color(0xFFEDF3F2);

  // ─── Status ───────────────────────────────────────────────────────────────
  static const Color success = Color(0xFF2B7549);
  static const Color successBg = Color(0xFFE4F3EA);
  static const Color warning = Color(0xFF9A6A00);
  static const Color warningBg = Color(0xFFFCF3E0);
  static const Color danger = Color(0xFFD64545);
  static const Color dangerBg = Color(0xFFFBEBEB);

  /// Small text on [warningBg] and [dangerBg], dark enough to read easily.
  static const Color warningInk = Color(0xFF7D5600);
  static const Color dangerInk = Color(0xFFB23030);
  static const Color info = Color(0xFF2F4AA8);
  static const Color infoBg = Color(0xFFE8ECFA);

  /// The two ticks of a message that was read: on the member's own dark bubble,
  /// and on white.
  static const Color seen = Color(0xFF7CCBFF);
  static const Color seenOnLight = Color(0xFF1C7ED6);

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

  // ─── Gradients ────────────────────────────────────────────────────────────
  /// Dark teal wash behind hero, deck and header areas.
  static const LinearGradient brandWash = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[abyss, night, midnight],
  );

  /// Behind a white icon or white words: chosen pills, step icons, the pay button.
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[brand, brandBright],
  );

  /// Behind the messages of a chat.
  static const LinearGradient chatWash = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[paper, brandSoft],
  );

  /// The sky of the welcome page, from night to the first light.
  static const LinearGradient dawn = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[night, midnight, brandBright, gold],
    stops: <double>[0, 0.45, 0.72, 1],
  );

  /// Behind the pills at the top of a photo, so they stay easy to read.
  static final LinearGradient photoTopScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[night.withValues(alpha: 0.35), night.withValues(alpha: 0)],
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
      sliderTheme: SliderThemeData(
        activeTrackColor: brand,
        thumbColor: brand,
        overlayColor: brand.withValues(alpha: 0.13),
        inactiveTrackColor: slate200,
        trackHeight: 4,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: brand,
        foregroundColor: Colors.white,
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
