import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class FourBTheme {
  static ThemeData light() => _build(
    ColorScheme.fromSeed(
      seedColor: FourBColors.teal,
      primary: FourBColors.teal,
      onPrimary: Colors.white,
      primaryContainer: FourBColors.tealSoft,
      onPrimaryContainer: FourBColors.teal,
      secondary: FourBColors.amber,
      onSecondary: FourBColors.ink,
      secondaryContainer: FourBColors.amberSoft,
      onSecondaryContainer: FourBColors.ink,
      surface: FourBColors.sand,
      onSurface: FourBColors.ink,
    ),
  );

  static ThemeData dark() => _build(
    ColorScheme.fromSeed(
      seedColor: FourBColors.teal,
      brightness: Brightness.dark,
      primary: FourBColors.tealSoft,
      onPrimary: FourBColors.night,
      primaryContainer: FourBColors.teal,
      onPrimaryContainer: FourBColors.tealSoft,
      secondary: FourBColors.amber,
      onSecondary: FourBColors.ink,
      secondaryContainer: FourBColors.amberSoft,
      onSecondaryContainer: FourBColors.ink,
      surface: FourBColors.night,
      onSurface: FourBColors.sand,
    ),
  );

  static ThemeData _build(ColorScheme colors) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FourBRadius.control),
    );
    const minimumSize = Size(minTapTarget, minTapTarget);
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(minimumSize: minimumSize, shape: shape),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: minimumSize, shape: shape),
      ),
    );
  }
}
