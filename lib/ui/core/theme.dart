import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Forest Green (#2A4638) & Cream (#F2EBD8) palette tokens calibrated for
/// >= 4.5:1 WCAG AA body/secondary text contrast across light & dark schemes.
@immutable
class BasicsPalette extends ThemeExtension<BasicsPalette> {
  const BasicsPalette({
    required this.canvas,
    required this.panel,
    required this.panelSubtle,
    required this.border,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.accent,
    required this.onAccent,
    required this.softAccentBg,
    required this.capsuleBg,
    required this.capsuleBorder,
    required this.capsuleInk,
    required this.capsuleDotIdle,
    required this.capsuleDotActive,
    required this.warnInk,
    required this.warnBg,
    required this.dangerInk,
    required this.dangerBg,
  });

  final Color canvas;
  final Color panel;
  final Color panelSubtle;
  final Color border;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color accent;
  final Color onAccent;
  final Color softAccentBg;
  final Color capsuleBg;
  final Color capsuleBorder;
  final Color capsuleInk;
  final Color capsuleDotIdle;
  final Color capsuleDotActive;
  final Color warnInk;
  final Color warnBg;
  final Color dangerInk;
  final Color dangerBg;

  static const BasicsPalette light = BasicsPalette(
    canvas: Color(0xFFF2EBD8),
    panel: Color(0xFFFAF6EB),
    panelSubtle: Color(0xFFE7DFCB),
    border: Color(0xFFD2C8B0),
    inkPrimary: Color(0xFF2A4638),
    inkSecondary: Color(0xFF3A5748),
    accent: Color(0xFF2A4638),
    onAccent: Color(0xFFF2EBD8),
    softAccentBg: Color(0xFFDCE5DC),
    capsuleBg: Color(0xFF2A4638),
    capsuleBorder: Color(0xFF1F362A),
    capsuleInk: Color(0xFFF2EBD8),
    capsuleDotIdle: Color(0xFFA7D4B6),
    capsuleDotActive: Color(0xFFFDE68A),
    warnInk: Color(0xFF753B00),
    warnBg: Color(0xFFF6E3C4),
    dangerInk: Color(0xFF991B1B),
    dangerBg: Color(0xFFFADBD8),
  );

  static const BasicsPalette dark = BasicsPalette(
    canvas: Color(0xFF182920),
    panel: Color(0xFF20362B),
    panelSubtle: Color(0xFF2A4638),
    border: Color(0xFF3C5C4B),
    inkPrimary: Color(0xFFF2EBD8),
    inkSecondary: Color(0xFFD8D0BB),
    accent: Color(0xFFF2EBD8),
    onAccent: Color(0xFF182920),
    softAccentBg: Color(0xFF2F4E3F),
    capsuleBg: Color(0xFF253E32),
    capsuleBorder: Color(0xFF476C58),
    capsuleInk: Color(0xFFF2EBD8),
    capsuleDotIdle: Color(0xFF9EE0B4),
    capsuleDotActive: Color(0xFFFCD34D),
    warnInk: Color(0xFFFCD34D),
    warnBg: Color(0xFF3E2D0C),
    dangerInk: Color(0xFFFCA5A5),
    dangerBg: Color(0xFF451919),
  );

  SystemUiOverlayStyle systemOverlayStyle(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      statusBarBrightness: brightness,
      systemNavigationBarColor: panel,
      systemNavigationBarDividerColor: border,
      systemNavigationBarIconBrightness:
          isLight ? Brightness.dark : Brightness.light,
    );
  }

  @override
  BasicsPalette copyWith({
    Color? canvas,
    Color? panel,
    Color? panelSubtle,
    Color? border,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? accent,
    Color? onAccent,
    Color? softAccentBg,
    Color? capsuleBg,
    Color? capsuleBorder,
    Color? capsuleInk,
    Color? capsuleDotIdle,
    Color? capsuleDotActive,
    Color? warnInk,
    Color? warnBg,
    Color? dangerInk,
    Color? dangerBg,
  }) {
    return BasicsPalette(
      canvas: canvas ?? this.canvas,
      panel: panel ?? this.panel,
      panelSubtle: panelSubtle ?? this.panelSubtle,
      border: border ?? this.border,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      softAccentBg: softAccentBg ?? this.softAccentBg,
      capsuleBg: capsuleBg ?? this.capsuleBg,
      capsuleBorder: capsuleBorder ?? this.capsuleBorder,
      capsuleInk: capsuleInk ?? this.capsuleInk,
      capsuleDotIdle: capsuleDotIdle ?? this.capsuleDotIdle,
      capsuleDotActive: capsuleDotActive ?? this.capsuleDotActive,
      warnInk: warnInk ?? this.warnInk,
      warnBg: warnBg ?? this.warnBg,
      dangerInk: dangerInk ?? this.dangerInk,
      dangerBg: dangerBg ?? this.dangerBg,
    );
  }

  @override
  BasicsPalette lerp(ThemeExtension<BasicsPalette>? other, double t) {
    if (other is! BasicsPalette) return this;
    return BasicsPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      panel: Color.lerp(panel, other.panel, t)!,
      panelSubtle: Color.lerp(panelSubtle, other.panelSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      softAccentBg: Color.lerp(softAccentBg, other.softAccentBg, t)!,
      capsuleBg: Color.lerp(capsuleBg, other.capsuleBg, t)!,
      capsuleBorder: Color.lerp(capsuleBorder, other.capsuleBorder, t)!,
      capsuleInk: Color.lerp(capsuleInk, other.capsuleInk, t)!,
      capsuleDotIdle: Color.lerp(capsuleDotIdle, other.capsuleDotIdle, t)!,
      capsuleDotActive:
          Color.lerp(capsuleDotActive, other.capsuleDotActive, t)!,
      warnInk: Color.lerp(warnInk, other.warnInk, t)!,
      warnBg: Color.lerp(warnBg, other.warnBg, t)!,
      dangerInk: Color.lerp(dangerInk, other.dangerInk, t)!,
      dangerBg: Color.lerp(dangerBg, other.dangerBg, t)!,
    );
  }
}

ThemeData buildBasicsTheme(Brightness brightness) {
  final p = brightness == Brightness.light
      ? BasicsPalette.light
      : BasicsPalette.dark;

  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.accent,
    onPrimary: p.onAccent,
    secondary: p.inkSecondary,
    onSecondary: p.onAccent,
    error: p.dangerInk,
    onError: Colors.white,
    surface: p.panel,
    onSurface: p.inkPrimary,
    outline: p.border,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'AtkinsonHyperlegible',
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    extensions: <ThemeExtension<dynamic>>[p],
    dividerColor: p.border,
    dividerTheme: DividerThemeData(
      color: p.border,
      thickness: 1,
      space: 1,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.softAccentBg,
      selectionHandleColor: p.accent,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(p.border),
      radius: const Radius.circular(4),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      foregroundColor: p.inkPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      systemOverlayStyle: p.systemOverlayStyle(brightness),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.panel,
      indicatorColor: p.softAccentBg,
      elevation: 0,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? p.inkPrimary : p.inkSecondary,
          size: 24,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'AtkinsonHyperlegible',
          fontSize: 12.5,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: selected ? p.inkPrimary : p.inkSecondary,
        );
      }),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.panel,
      indicatorColor: p.softAccentBg,
      selectedIconTheme: IconThemeData(color: p.inkPrimary, size: 24),
      unselectedIconTheme: IconThemeData(color: p.inkSecondary, size: 24),
      selectedLabelTextStyle: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 12.5,
        fontWeight: FontWeight.w700,
        color: p.inkPrimary,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        color: p.inkSecondary,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: p.inkPrimary,
      ),
      contentTextStyle: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 15,
        height: 1.48,
        color: p.inkPrimary,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.capsuleBg,
      contentTextStyle: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 14,
        color: p.capsuleInk,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: p.capsuleBorder),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.onAccent;
        return p.inkSecondary;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return p.accent;
        return p.panelSubtle;
      }),
      trackOutlineColor: WidgetStatePropertyAll(p.border),
    ),
    // Barlow Condensed is reserved strictly for display headings and wordmark.
    textTheme: TextTheme(
      displaySmall: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.35,
        height: 1.04,
        color: p.inkPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontSize: 26,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        height: 1.1,
        color: p.inkPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        height: 1.3,
        color: p.inkPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 15.5,
        height: 1.5,
        color: p.inkPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: 'AtkinsonHyperlegible',
        fontSize: 13.5,
        height: 1.42,
        color: p.inkSecondary,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.panel,
      labelStyle: TextStyle(color: p.inkSecondary),
      hintStyle: TextStyle(color: p.inkSecondary),
      helperStyle: TextStyle(color: p.inkSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: p.accent, width: 2),
      ),
    ),
  );
}

extension BasicsThemeX on BuildContext {
  BasicsPalette get palette =>
      Theme.of(this).extension<BasicsPalette>() ?? BasicsPalette.light;
}
