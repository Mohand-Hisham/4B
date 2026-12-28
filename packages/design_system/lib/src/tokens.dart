import 'package:material_ui/material_ui.dart';

/// Raw values from docs/DESIGN.md. Screens use [FourBColors] instead.
abstract final class FourBPalette {
  static const hibiscus50 = Color(0xFFFDF2F7);
  static const hibiscus100 = Color(0xFFFBE3EE);
  static const hibiscus300 = Color(0xFFEE97BF);
  static const hibiscus500 = Color(0xFFC7357A);
  static const hibiscus600 = Color(0xFFA3195B);
  static const hibiscus700 = Color(0xFF84124A);
  static const hibiscus800 = Color(0xFF640F39);
  static const hibiscus900 = Color(0xFF430A26);

  static const ink0 = Color(0xFFFFFFFF);
  static const ink50 = Color(0xFFF7F6F8);
  static const ink100 = Color(0xFFEFEDF1);
  static const ink200 = Color(0xFFE0DDE4);
  static const ink300 = Color(0xFFC9C4CF);
  static const ink400 = Color(0xFF9D96A6);
  static const ink500 = Color(0xFF696273);
  static const ink600 = Color(0xFF565060);
  static const ink700 = Color(0xFF3D3846);
  static const ink800 = Color(0xFF29252F);
  static const ink900 = Color(0xFF1C1921);
  static const ink950 = Color(0xFF121015);

  static const saffron100 = Color(0xFFFDF0D2);
  static const saffron300 = Color(0xFFF8D078);
  static const saffron500 = Color(0xFFEBA91F);
  static const saffron700 = Color(0xFF8A5A00);
  static const saffron900 = Color(0xFF3D2800);

  static const green100 = Color(0xFFDDF3E6);
  static const green300 = Color(0xFF7DD3A2);
  static const green600 = Color(0xFF14794A);
  static const green900 = Color(0xFF0C3321);

  static const vermilion100 = Color(0xFFFDE5DC);
  static const vermilion300 = Color(0xFFFF9F80);
  static const vermilion600 = Color(0xFFC03A0B);
  static const vermilion900 = Color(0xFF471705);

  static const blue100 = Color(0xFFDFEBFB);
  static const blue300 = Color(0xFF8DBBF2);
  static const blue600 = Color(0xFF1F62B5);
  static const blue900 = Color(0xFF0E2A4D);
}

/// The colour roles of one theme. Both themes have the same roles.
class FourBColors {
  const FourBColors._({
    required this.surfacePage,
    required this.surfaceCard,
    required this.surfaceSheet,
    required this.surfaceField,
    required this.surfaceSelected,
    required this.surfaceDisabled,
    required this.surfaceScrim,
    required this.brandDefault,
    required this.brandPressed,
    required this.brandSubtle,
    required this.brandOn,
    required this.textPrimary,
    required this.textSecondary,
    required this.textPlaceholder,
    required this.textDisabled,
    required this.textBrand,
    required this.borderSubtle,
    required this.borderStrong,
    required this.borderFocus,
    required this.success,
    required this.successSubtle,
    required this.warning,
    required this.warningSubtle,
    required this.danger,
    required this.dangerSubtle,
    required this.info,
    required this.infoSubtle,
    required this.statusOn,
    required this.rating,
    required this.mapLand,
    required this.mapRoad,
    required this.mapRoadEdge,
    required this.mapWater,
    required this.mapPark,
    required this.mapRoute,
    required this.mapPickup,
    required this.cardShadow,
    required this.sheetShadow,
  });

  static const light = FourBColors._(
    surfacePage: FourBPalette.ink50,
    surfaceCard: FourBPalette.ink0,
    surfaceSheet: FourBPalette.ink0,
    surfaceField: FourBPalette.ink100,
    surfaceSelected: FourBPalette.hibiscus50,
    surfaceDisabled: FourBPalette.ink100,
    // ink/900 at 48%
    surfaceScrim: Color(0x7A1C1921),
    brandDefault: FourBPalette.hibiscus600,
    brandPressed: FourBPalette.hibiscus700,
    brandSubtle: FourBPalette.hibiscus100,
    brandOn: FourBPalette.ink0,
    textPrimary: FourBPalette.ink900,
    textSecondary: FourBPalette.ink600,
    textPlaceholder: FourBPalette.ink500,
    textDisabled: FourBPalette.ink400,
    textBrand: FourBPalette.hibiscus600,
    borderSubtle: FourBPalette.ink200,
    borderStrong: FourBPalette.ink500,
    borderFocus: FourBPalette.hibiscus600,
    success: FourBPalette.green600,
    successSubtle: FourBPalette.green100,
    warning: FourBPalette.saffron700,
    warningSubtle: FourBPalette.saffron100,
    danger: FourBPalette.vermilion600,
    dangerSubtle: FourBPalette.vermilion100,
    info: FourBPalette.blue600,
    infoSubtle: FourBPalette.blue100,
    statusOn: FourBPalette.ink0,
    rating: FourBPalette.saffron500,
    mapLand: FourBPalette.ink100,
    mapRoad: FourBPalette.ink0,
    mapRoadEdge: FourBPalette.ink400,
    mapWater: FourBPalette.blue100,
    mapPark: FourBPalette.green100,
    mapRoute: FourBPalette.hibiscus600,
    mapPickup: FourBPalette.ink900,
    // ink/900 at 8%, matched by eye
    cardShadow: Color(0x141C1921),
    // ink/900 at 12%, matched by eye
    sheetShadow: Color(0x1F1C1921),
  );

  static const dark = FourBColors._(
    surfacePage: FourBPalette.ink950,
    surfaceCard: FourBPalette.ink900,
    surfaceSheet: FourBPalette.ink800,
    surfaceField: FourBPalette.ink700,
    surfaceSelected: FourBPalette.hibiscus900,
    surfaceDisabled: FourBPalette.ink700,
    // black at 64%
    surfaceScrim: Color(0xA3000000),
    brandDefault: FourBPalette.hibiscus500,
    brandPressed: FourBPalette.hibiscus600,
    brandSubtle: FourBPalette.hibiscus800,
    brandOn: FourBPalette.ink0,
    textPrimary: FourBPalette.ink50,
    textSecondary: FourBPalette.ink300,
    textPlaceholder: FourBPalette.ink300,
    textDisabled: FourBPalette.ink500,
    textBrand: FourBPalette.hibiscus300,
    borderSubtle: FourBPalette.ink700,
    borderStrong: FourBPalette.ink400,
    borderFocus: FourBPalette.hibiscus300,
    success: FourBPalette.green300,
    successSubtle: FourBPalette.green900,
    warning: FourBPalette.saffron300,
    warningSubtle: FourBPalette.saffron900,
    danger: FourBPalette.vermilion300,
    dangerSubtle: FourBPalette.vermilion900,
    info: FourBPalette.blue300,
    infoSubtle: FourBPalette.blue900,
    statusOn: FourBPalette.ink950,
    rating: FourBPalette.saffron300,
    mapLand: FourBPalette.ink950,
    mapRoad: FourBPalette.ink700,
    mapRoadEdge: FourBPalette.ink400,
    mapWater: FourBPalette.blue900,
    mapPark: FourBPalette.green900,
    mapRoute: FourBPalette.hibiscus300,
    mapPickup: FourBPalette.ink0,
    // black at 30%, matched by eye
    cardShadow: Color(0x4D000000),
    // black at 50%, matched by eye
    sheetShadow: Color(0x80000000),
  );

  /// The roles for what lies on a real map, which is light in both themes.
  static const onMap = light;

  /// The roles for the theme around [context].
  static FourBColors of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? dark : light;

  final Color surfacePage;
  final Color surfaceCard;
  final Color surfaceSheet;
  final Color surfaceField;
  final Color surfaceSelected;
  final Color surfaceDisabled;
  final Color surfaceScrim;
  final Color brandDefault;
  final Color brandPressed;
  final Color brandSubtle;
  final Color brandOn;
  final Color textPrimary;
  final Color textSecondary;
  final Color textPlaceholder;
  final Color textDisabled;
  final Color textBrand;
  final Color borderSubtle;
  final Color borderStrong;
  final Color borderFocus;
  final Color success;
  final Color successSubtle;
  final Color warning;
  final Color warningSubtle;
  final Color danger;
  final Color dangerSubtle;
  final Color info;
  final Color infoSubtle;
  final Color statusOn;
  final Color rating;
  final Color mapLand;
  final Color mapRoad;
  final Color mapRoadEdge;
  final Color mapWater;
  final Color mapPark;
  final Color mapRoute;
  final Color mapPickup;
  final Color cardShadow;
  final Color sheetShadow;
}

/// All gaps and padding.
abstract final class FourBSpacing {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s40 = 40.0;
  static const s56 = 56.0;

  static const screenEdge = s20;
}

abstract final class FourBRadius {
  /// Chips.
  static const sm = 8.0;

  /// Inputs.
  static const md = 12.0;

  /// Cards.
  static const lg = 16.0;

  /// Bottom sheets.
  static const xl = 28.0;
}

/// The type styles. Colour comes from the theme.
abstract final class FourBType {
  static const _base = TextStyle(
    fontFamily: 'ReadexPro',
    package: 'fourb_design_system',
    letterSpacing: 0,
    leadingDistribution: TextLeadingDistribution.even,
  );

  static final display = _style(32, 40, FontWeight.w600);
  static final fare = _style(28, 32, FontWeight.w600);
  static final titleLarge = _style(24, 32, FontWeight.w600);
  static final titleMedium = _style(20, 28, FontWeight.w600);
  static final titleSmall = _style(17, 24, FontWeight.w600);
  static final bodyLarge = _style(16, 24, FontWeight.w400);
  static final bodyMedium = _style(14, 20, FontWeight.w400);
  static final labelLarge = _style(16, 24, FontWeight.w500);
  static final labelMedium = _style(14, 20, FontWeight.w500);
  static final caption = _style(12, 16, FontWeight.w400);

  static TextStyle _style(double size, double lineHeight, FontWeight weight) =>
      _base.copyWith(
        fontSize: size,
        height: lineHeight / size,
        fontWeight: weight,
      );
}

/// The smallest tap target allowed by QLT-1.
const minTapTarget = 48.0;

/// The height of buttons and text fields at normal text size.
const controlHeight = 52.0;
