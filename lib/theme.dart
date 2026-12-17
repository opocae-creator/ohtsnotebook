import 'package:material_ui/material_ui.dart';

/// 흰색과 탁한 회색만 쓰는 색상표.
abstract final class Palette {
  static const ink = Color(0xFF2F3136);
  static const subtle = Color(0xFF6B6E75);
  static const faint = Color(0xFFA3A6AC);
  static const line = Color(0xFFE3E4E6);
  static const surface = Color(0xFFF4F4F5);
  static const fill = Color(0xFFE9EAEC);
  static const danger = Color(0xFF9A4B4B);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.light(
    primary: Palette.ink,
    onPrimary: Colors.white,
    primaryContainer: Palette.fill,
    onPrimaryContainer: Palette.ink,
    secondary: Palette.subtle,
    onSecondary: Colors.white,
    secondaryContainer: Palette.fill,
    onSecondaryContainer: Palette.ink,
    tertiary: Palette.subtle,
    surface: Colors.white,
    onSurface: Palette.ink,
    onSurfaceVariant: Palette.subtle,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Colors.white,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: Palette.surface,
    outline: Palette.faint,
    outlineVariant: Palette.line,
    error: Palette.danger,
  );
  final rounded = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: Palette.ink,
        fontSize: 20,
        fontWeight: FontWeight.w600,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: Palette.line,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: Palette.surface,
      border: border(Colors.transparent),
      enabledBorder: border(Colors.transparent),
      focusedBorder: border(Palette.subtle),
      errorBorder: border(Palette.danger),
      focusedErrorBorder: border(Palette.danger),
      hintStyle: const TextStyle(color: Palette.faint),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: rounded,
        minimumSize: const Size(64, 48),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: rounded,
        minimumSize: const Size(64, 48),
        side: const BorderSide(color: Palette.line),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: Palette.ink,
      side: const BorderSide(color: Palette.line),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      showCheckmark: false,
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: Palette.ink,
      foregroundColor: Colors.white,
      elevation: 1,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Palette.fill,
      height: 68,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Palette.ink,
    ),
  );
}
