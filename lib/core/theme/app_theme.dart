import 'package:flutter/material.dart';

/// App theme: two polished modes, same clinic identity.
///
/// * Light mode — blue + white. Primary blue, white surfaces, soft
///   blue-grey background. The old white/blue/green identity is retired:
///   there is no green in the palette; success/positive states use the
///   primary blue.
/// * Dark mode — Claude Code colors. Very dark warm charcoal background
///   (#1E1E1E / #262624, warm — not blue-black), warm off-white / cream
///   text (#F5F4F0), muted warm greys, and Claude's signature warm
///   orange / coral accent (#D97757) for primary actions, highlights,
///   selected states and the success checkmark.
///
/// Default font is Tajawal (bundled, no runtime Google Fonts).
class AppTheme {
  AppTheme._();

  // ---- Light palette (blue + white) ------------------------------------
  static const Color primaryBlue = Color(0xFF0E63C8);
  static const Color primaryBlueDark = Color(0xFF0A3D7A);
  static const Color primaryBlueLight = Color(0xFF2E86E8);
  static const Color primaryContainerLight = Color(0xFFDCEBFB);
  static const Color background = Color(0xFFF5F8FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceLow = Color(0xFFF0F4F9);
  static const Color textDark = Color(0xFF16233A);
  static const Color textMutedLight = Color(0xFF5A6B82);
  static const Color outlineLight = Color(0xFFD5DEE9);
  static const Color outlineVariantLight = Color(0xFFE6ECF3);

  // ---- Dark palette (Claude Code) ---------------------------------------
  static const Color claudeOrange = Color(0xFFD97757);
  static const Color claudeOrangeLight = Color(0xFFF0A58C);
  static const Color claudeOrangeContainer = Color(0xFF4A2C22);
  static const Color darkBackground = Color(0xFF1E1E1E);
  static const Color darkSurface = Color(0xFF262624);
  static const Color darkSurfaceLow = Color(0xFF232322);
  static const Color darkSurfaceContainer = Color(0xFF2B2B29);
  static const Color darkSurfaceHigh = Color(0xFF323230);
  static const Color creamText = Color(0xFFF5F4F0);
  static const Color creamMuted = Color(0xFFA8A29A);
  static const Color darkOutline = Color(0xFF3A3A37);
  static const Color darkOutlineVariant = Color(0xFF2E2E2C);

  /// Brand mark background: deep blue → bright blue. The logo motif
  /// itself (ear + sound waves) is unchanged; only the green is gone.
  static const LinearGradient logoGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBlueLight, primaryBlueDark],
  );

  // ---- Color schemes ------------------------------------------------------

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: primaryBlue,
    onPrimary: Colors.white,
    primaryContainer: primaryContainerLight,
    onPrimaryContainer: primaryBlueDark,
    secondary: Color(0xFF3E7CB1),
    onSecondary: Colors.white,
    secondaryContainer: Color(0xFFE3EFFA),
    onSecondaryContainer: Color(0xFF0F3A5E),
    tertiary: Color(0xFF6B9FD8),
    onTertiary: Colors.white,
    tertiaryContainer: Color(0xFFE3EFFA),
    onTertiaryContainer: Color(0xFF0F3A5E),
    error: Color(0xFFC62828),
    onError: Colors.white,
    errorContainer: Color(0xFFFDECEA),
    onErrorContainer: Color(0xFF7A1F1F),
    surface: surface,
    onSurface: textDark,
    surfaceContainerLowest: surface,
    surfaceContainerLow: surfaceLow,
    surfaceContainer: Color(0xFFE8EEF5),
    surfaceContainerHigh: Color(0xFFDDE6F0),
    surfaceContainerHighest: Color(0xFFD3DEE9),
    onSurfaceVariant: textMutedLight,
    outline: outlineLight,
    outlineVariant: outlineVariantLight,
    shadow: Color(0x1A16233A),
    scrim: Color(0x8016233A),
    inverseSurface: Color(0xFF22314A),
    onInverseSurface: Color(0xFFEAF1F8),
    inversePrimary: Color(0xFF9CC3EE),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: claudeOrange,
    onPrimary: darkBackground,
    primaryContainer: claudeOrangeContainer,
    onPrimaryContainer: claudeOrangeLight,
    secondary: Color(0xFF7C8DA6),
    onSecondary: darkBackground,
    secondaryContainer: Color(0xFF2A2E33),
    onSecondaryContainer: Color(0xFFB9C6D4),
    tertiary: Color(0xFFD9A441),
    onTertiary: darkBackground,
    tertiaryContainer: Color(0xFF3A2F1E),
    onTertiaryContainer: Color(0xFFE8C98A),
    error: Color(0xFFEB8A7A),
    onError: darkBackground,
    errorContainer: Color(0xFF3D2320),
    onErrorContainer: Color(0xFFF2B8AC),
    surface: darkSurface,
    onSurface: creamText,
    surfaceContainerLowest: darkBackground,
    surfaceContainerLow: darkSurfaceLow,
    surfaceContainer: darkSurfaceContainer,
    surfaceContainerHigh: darkSurfaceHigh,
    surfaceContainerHighest: Color(0xFF3A3A37),
    onSurfaceVariant: creamMuted,
    outline: darkOutline,
    outlineVariant: darkOutlineVariant,
    shadow: Color(0x66000000),
    scrim: Color(0xB3000000),
    inverseSurface: Color(0xFFEDEBE6),
    onInverseSurface: Color(0xFF262624),
    inversePrimary: Color(0xFFB65A3E),
  );

  // ---- Shared text theme (Tajawal, clear hierarchy) ----------------------

  static TextTheme _textTheme(ColorScheme scheme) {
    final onSurface = scheme.onSurface;
    final muted = scheme.onSurfaceVariant;
    return TextTheme(
      displaySmall: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        color: onSurface,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w800,
        color: onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w800,
        color: onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      titleSmall: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      bodyLarge: TextStyle(fontSize: 16, color: onSurface),
      bodyMedium: TextStyle(fontSize: 14.5, color: onSurface),
      bodySmall: TextStyle(fontSize: 12.5, color: muted),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: onSurface,
      ),
      labelMedium: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: muted,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: muted,
      ),
    );
  }

  // ---- Theme builders ------------------------------------------------------

  static ThemeData _build(ColorScheme scheme) {
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Tajawal',
      colorScheme: scheme,
      brightness: scheme.brightness,
      scaffoldBackgroundColor: scheme.surfaceContainerLowest,
      textTheme: _textTheme(scheme),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        toolbarHeight: 56,
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: scheme.surface,
        elevation: 0,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          elevation: 1,
          shadowColor: scheme.shadow,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.outline, width: 1.2),
          padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(foregroundColor: scheme.onSurfaceVariant),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 3,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
        labelStyle: TextStyle(color: scheme.onSurfaceVariant),
        hintStyle: TextStyle(color: scheme.onSurfaceVariant),
        prefixIconColor: scheme.onSurfaceVariant,
        suffixIconColor: scheme.onSurfaceVariant,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainer,
        selectedColor: scheme.primaryContainer,
        labelStyle: TextStyle(fontSize: 13, color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(fontSize: 13, color: scheme.onSurface),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        iconColor: scheme.primary,
        titleTextStyle: TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: TextStyle(
          fontSize: 13,
          color: scheme.onSurfaceVariant,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: scheme.onSurface,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: TextStyle(color: scheme.onInverseSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.primaryContainer;
            }
            return scheme.surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return scheme.onPrimaryContainer;
            }
            return scheme.onSurfaceVariant;
          }),
          side: WidgetStateProperty.all(
            BorderSide(color: scheme.outlineVariant),
          ),
          shape: WidgetStateProperty.all(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.onPrimary;
          return scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.outline;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return null;
        }),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return scheme.primary;
          return scheme.onSurfaceVariant;
        }),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.iOS: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.macOS: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.windows: FadeSlidePageTransitionsBuilder(),
          TargetPlatform.linux: FadeSlidePageTransitionsBuilder(),
        },
      ),
    );
  }

  /// Light theme: blue + white.
  static ThemeData get light => _build(_lightScheme);

  /// Dark theme: Claude Code — warm charcoal, cream text, orange accent.
  static ThemeData get dark => _build(_darkScheme);

  /// The accent used for success states: primary blue in light mode,
  /// Claude orange in dark mode. Never green.
  static Color successColor(BuildContext context) =>
      Theme.of(context).colorScheme.primary;

  /// Soft tinted background for the success check circle.
  static Color successContainer(BuildContext context) =>
      Theme.of(context).colorScheme.primaryContainer;
}

/// Page transition: gentle fade + upward slide.
///
/// Applied to every pushed route on every platform so navigation feels
/// smooth and modern without being distracting.
class FadeSlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const FadeSlidePageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
