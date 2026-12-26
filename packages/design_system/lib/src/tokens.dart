import 'dart:ui';

/// The 4B palette: deep teal with warm amber.
abstract final class FourBColors {
  static const teal = Color(0xFF0B5351);
  static const tealSoft = Color(0xFFCDE8E4);
  static const amber = Color(0xFFF2A33A);
  static const amberSoft = Color(0xFFFFE3B8);
  static const sand = Color(0xFFFBF7F0);
  static const ink = Color(0xFF1B2726);
  static const night = Color(0xFF0F1918);
}

abstract final class FourBSpacing {
  static const small = 8.0;
  static const medium = 16.0;
  static const large = 24.0;
  static const extraLarge = 40.0;
}

abstract final class FourBRadius {
  static const control = 16.0;
  static const card = 28.0;
}

/// The smallest tap target allowed by QLT-1.
const minTapTarget = 48.0;
