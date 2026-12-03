import 'package:flutter/material.dart';
import 'package:stollmly_base/stollmly_base.dart' show StollmlyPalette;

/// パステル調のテーマ。色と角丸は [StollmlyPalette] が正。
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final p = dark ? StollmlyPalette.dark : StollmlyPalette.light;
  final background = Color(p.background);
  final card = Color(p.card);
  final text = Color(p.text);
  final scheme = ColorScheme.fromSeed(
    seedColor: Color(p.primary),
    brightness: brightness,
    primary: Color(p.primary),
    onPrimary: dark ? const Color(0xFF3D0A1E) : Colors.white,
    secondary: Color(p.secondary),
    onSecondary: dark ? const Color(0xFF1E153A) : Colors.white,
    surface: background,
    onSurface: text,
    surfaceContainerLow: card,
    surfaceContainerHighest: dark ? const Color(0xFF2F2640) : const Color(0xFFF3EDF5),
  );
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(p.radiusMd));

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'NotoSansJP',
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(p.radiusLg),
        side: BorderSide(color: scheme.primary.withValues(alpha: dark ? 0.22 : 0.18)),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: scheme.primary.withValues(alpha: 0.18),
      elevation: 0,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: card,
      indicatorColor: scheme.primary.withValues(alpha: 0.18),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: dark ? 0.7 : 0.8),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(p.radiusMd), borderSide: BorderSide.none),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: rounded)),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.primary.withValues(alpha: 0.25)),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: rounded),
  );
}
