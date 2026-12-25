import 'package:material_ui/material_ui.dart';

/// Deep mosque-tile green for the app, marigold kept for the sun and what
/// comes next.
abstract final class AppColors {
  static const emerald = Color(0xFF0E5C4A);
  static const mint = Color(0xFF7FD6B9);
  static const marigold = Color(0xFFF2B441);
}

/// The one look of the app, light and dark.
ThemeData appTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color pick(int light, int night) => Color(dark ? night : light);

  final colors =
      ColorScheme.fromSeed(
        seedColor: AppColors.emerald,
        brightness: brightness,
      ).copyWith(
        primary: dark ? AppColors.mint : AppColors.emerald,
        onPrimary: pick(0xFFFFFFFF, 0xFF00291F),
        primaryContainer: pick(0xFFD2ECE2, 0xFF1D4A3D),
        onPrimaryContainer: pick(0xFF06382C, 0xFFD5F5EA),
        secondaryContainer: pick(0xFFD2ECE2, 0xFF1D4A3D),
        onSecondaryContainer: pick(0xFF06382C, 0xFFD5F5EA),
        surface: pick(0xFFF1F5F3, 0xFF0B1311),
        onSurface: pick(0xFF12241F, 0xFFE6EEEB),
        onSurfaceVariant: pick(0xFF52665F, 0xFFA7B8B2),
        surfaceContainerLow: pick(0xFFFFFFFF, 0xFF141F1C),
        surfaceContainer: pick(0xFFFFFFFF, 0xFF18241F),
        surfaceContainerHigh: pick(0xFFFFFFFF, 0xFF1C2925),
        surfaceContainerHighest: pick(0xFFE5ECE9, 0xFF24332E),
        outlineVariant: pick(0xFFDAE4DF, 0xFF2C3C37),
      );

  RoundedRectangleBorder round(double radius) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  UnderlineInputBorder field([BorderSide side = BorderSide.none]) =>
      UnderlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: side,
      );
  const family = 'Roboto';
  const buttonText = TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: family,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: colors.onSurface,
      ),
    ),
    cardTheme: CardThemeData(
      color: colors.surfaceContainerLow,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: round(20),
      clipBehavior: Clip.antiAlias,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surfaceContainerLow,
      indicatorColor: colors.primaryContainer,
      elevation: 0,
      height: 72,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: colors.primary,
      foregroundColor: colors.onPrimary,
      elevation: 2,
      shape: round(18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: round(14),
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: round(14),
        side: BorderSide(color: colors.outlineVariant),
        textStyle: buttonText,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: colors.surfaceContainerLow,
        selectedBackgroundColor: colors.primary,
        selectedForegroundColor: colors.onPrimary,
        side: BorderSide(color: colors.outlineVariant),
        shape: round(14),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: colors.surfaceContainerLow,
      side: BorderSide(color: colors.outlineVariant),
      shape: round(12),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: colors.surfaceContainerHighest,
      border: field(),
      enabledBorder: field(),
      focusedBorder: field(BorderSide(color: colors.primary, width: 2)),
    ),
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerHighest,
        border: field(),
        enabledBorder: field(),
        focusedBorder: field(BorderSide(color: colors.primary, width: 2)),
      ),
    ),
    checkboxTheme: const CheckboxThemeData(shape: CircleBorder()),
    listTileTheme: ListTileThemeData(iconColor: colors.onSurfaceVariant),
    dividerTheme: DividerThemeData(color: colors.outlineVariant),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.surfaceContainerHigh,
      shape: round(24),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.surfaceContainerHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: round(14),
    ),
  );
}
