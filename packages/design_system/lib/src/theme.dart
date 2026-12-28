import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

abstract final class FourBTheme {
  static ThemeData light() => _build(FourBColors.light, Brightness.light);

  static ThemeData dark() => _build(FourBColors.dark, Brightness.dark);

  static ThemeData _build(FourBColors c, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: c.brandDefault,
      onPrimary: c.brandOn,
      primaryContainer: c.brandSubtle,
      onPrimaryContainer: c.textBrand,
      secondary: c.brandDefault,
      onSecondary: c.brandOn,
      secondaryContainer: c.surfaceSelected,
      onSecondaryContainer: c.textBrand,
      error: c.danger,
      onError: c.statusOn,
      errorContainer: c.dangerSubtle,
      onErrorContainer: c.danger,
      surface: c.surfaceCard,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      surfaceContainerLow: c.surfaceSheet,
      surfaceContainerHighest: c.surfaceField,
      outline: c.borderStrong,
      outlineVariant: c.borderSubtle,
      scrim: c.surfaceScrim,
    );
    final text = TextTheme(
      displaySmall: FourBType.display,
      headlineMedium: FourBType.fare,
      titleLarge: FourBType.titleLarge,
      titleMedium: FourBType.titleMedium,
      titleSmall: FourBType.titleSmall,
      bodyLarge: FourBType.bodyLarge,
      bodyMedium: FourBType.bodyMedium,
      bodySmall: FourBType.caption,
      labelLarge: FourBType.labelLarge,
      labelMedium: FourBType.labelMedium,
      labelSmall: FourBType.caption,
    ).apply(bodyColor: c.textPrimary, displayColor: c.textPrimary);

    const buttonSize = WidgetStatePropertyAll(
      Size(minTapTarget, controlHeight),
    );
    const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
      EdgeInsets.symmetric(
        horizontal: FourBSpacing.s24,
        vertical: FourBSpacing.s12,
      ),
    );
    final buttonText = WidgetStatePropertyAll(FourBType.labelLarge);
    WidgetStateProperty<Color> enabledOr(Color enabled, Color disabled) =>
        WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? disabled : enabled,
        );

    return ThemeData(
      colorScheme: scheme,
      fontFamily: FourBType.bodyLarge.fontFamily,
      textTheme: text,
      scaffoldBackgroundColor: c.surfaceCard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      iconTheme: IconThemeData(color: c.textPrimary, size: 24),
      appBarTheme: AppBarThemeData(
        backgroundColor: c.surfaceCard,
        foregroundColor: c.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        toolbarHeight: 64,
        titleTextStyle: FourBType.titleSmall.copyWith(color: c.textPrimary),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: buttonText,
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) return c.surfaceDisabled;
            return states.contains(WidgetState.pressed)
                ? c.brandPressed
                : c.brandDefault;
          }),
          foregroundColor: enabledOr(c.brandOn, c.textDisabled),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStatePropertyAll(BorderSide(color: c.borderStrong)),
          textStyle: buttonText,
          foregroundColor: enabledOr(c.textPrimary, c.textDisabled),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          minimumSize: buttonSize,
          padding: buttonPadding,
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          textStyle: buttonText,
          foregroundColor: enabledOr(c.textBrand, c.textDisabled),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.brandDefault
              : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(c.brandOn),
        side: BorderSide(color: c.borderStrong, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.borderFocus
              : c.borderStrong,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(FourBPalette.ink0),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.brandDefault
              : FourBPalette.ink500,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        // An empty icon keeps the thumb the same size in both positions.
        thumbIcon: const WidgetStatePropertyAll(Icon(null)),
      ),
      cardTheme: CardThemeData(
        color: c.surfaceCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FourBRadius.lg),
          side: BorderSide(color: c.borderSubtle),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surfaceSheet,
        modalBarrierColor: c.surfaceScrim,
        showDragHandle: true,
        dragHandleColor: c.borderStrong,
        dragHandleSize: const Size(40, 4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(FourBRadius.xl),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surfaceSheet,
        elevation: 0,
        height: 72,
        indicatorColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? c.textBrand
                : c.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => FourBType.labelMedium.copyWith(
            color: states.contains(WidgetState.selected)
                ? c.textBrand
                : c.textSecondary,
          ),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.textBrand),
    );
  }
}
