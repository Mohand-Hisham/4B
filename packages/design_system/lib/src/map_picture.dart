import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A drawing of Cairo for screens that need no real map: a route with place
/// names, or only the person's own position.
///
/// It paints [overlap] below its own bottom edge, so a sheet with rounded
/// corners can sit on top of it.
class MapPicture extends StatelessWidget {
  MapPicture.route({
    required String downtown,
    required String nile,
    required String maadi,
    this.overlap = FourBRadius.xl,
    super.key,
  }) : _labels = [
         (downtown, const Offset(196, 78)),
         (nile, const Offset(57, 289)),
         (maadi, const Offset(199, 365)),
       ];

  const MapPicture.position({this.overlap = FourBRadius.xl, super.key})
    : _labels = null;

  final List<(String, Offset)>? _labels;
  final double overlap;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _MapPainter(
      colors: FourBColors.of(context),
      labelStyle: Theme.of(context).textTheme.bodySmall!,
      labels: _labels,
      labelDirection: Directionality.of(context),
      overlap: overlap,
    ),
  );
}

class _MapPainter extends CustomPainter {
  const _MapPainter({
    required this.colors,
    required this.labelStyle,
    required this.labels,
    required this.labelDirection,
    required this.overlap,
  });

  final FourBColors colors;
  final TextStyle labelStyle;

  /// Null draws the position instead of the route.
  final List<(String, Offset)>? labels;
  final TextDirection labelDirection;
  final double overlap;

  /// The drawing in the design is 390 wide, with 456 above the sheet.
  static const _width = 390.0;
  static const _height = 456.0;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & Size(size.width, size.height + overlap);
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(area, Paint()..color = colors.mapLand);
    // On a short screen, the middle of the route stays in view.
    final scale = max(size.width / _width, area.height / 844);
    canvas
      ..translate(
        (size.width - _width * scale) / 2,
        min(0, size.height / 2 + 16 - 234 * scale),
      )
      ..scale(scale);

    Path shape(List<Offset> points) => Path()..addPolygon(points, true);
    canvas
      ..drawPath(
        shape(const [
          Offset(14, -200),
          Offset(14, 0),
          Offset(22, 215),
          Offset(28, 335),
          Offset(40, _height),
          Offset(70, 844),
          Offset(120, 844),
          Offset(90, _height),
          Offset(76, 330),
          Offset(74, 215),
          Offset(76, 110),
          Offset(73, 0),
          Offset(73, -200),
        ]),
        Paint()..color = colors.mapWater,
      )
      ..drawPath(
        shape(const [
          Offset(276, 43),
          Offset(331, 30),
          Offset(338, 140),
          Offset(285, 150),
        ]),
        Paint()..color = colors.mapPark,
      )
      ..drawPath(
        shape(const [
          Offset(170, 323),
          Offset(247, 307),
          Offset(253, 398),
          Offset(177, 412),
        ]),
        Paint()..color = colors.mapPark,
      );

    void road(Offset a, Offset b, double width) {
      final reach = (b - a) * 2;
      canvas.drawLine(
        a - reach,
        b + reach,
        Paint()
          ..color = colors.mapRoad
          ..strokeWidth = width,
      );
    }

    for (final y in [96.0, 347.0, 459.0]) {
      road(Offset(0, y), Offset(_width, y - 82), 8);
    }
    road(const Offset(234, 0), const Offset(269, _height), 8);
    road(const Offset(330, 0), const Offset(366, _height), 8);
    road(const Offset(123, 0), const Offset(158, _height), 16);
    road(const Offset(0, 226), const Offset(_width, 143), 16);

    final labels = this.labels;
    if (labels == null) {
      const position = Offset(148, 274);
      canvas
        ..drawCircle(
          position,
          24,
          Paint()..color = colors.mapRoute.withValues(alpha: 0.2),
        )
        ..drawCircle(position, 11, Paint()..color = colors.surfaceSheet)
        ..drawCircle(position, 8, Paint()..color = colors.mapRoute)
        ..restore();
      return;
    }

    const pickup = Offset(148, 315);
    const destination = Offset(344, 153);
    canvas.drawPath(
      Path()..addPolygon(const [pickup, Offset(139, 197), destination], false),
      Paint()
        ..color = colors.mapRoute
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round,
    );
    final edge = Paint()..color = colors.surfaceSheet;
    canvas
      ..drawCircle(pickup, 13, edge)
      ..drawCircle(pickup, 11, Paint()..color = colors.mapPickup)
      ..drawCircle(pickup, 4, edge);
    void square(double side, double radius, Paint paint) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: destination, width: side, height: side),
        Radius.circular(radius),
      ),
      paint,
    );
    square(26, 8, edge);
    square(22, 6, Paint()..color = colors.mapRoute);
    square(8, 2, edge);

    for (final (label, center) in labels) {
      final painter = TextPainter(
        text: TextSpan(
          text: label,
          style: labelStyle.copyWith(color: colors.textSecondary),
        ),
        textDirection: labelDirection,
      )..layout();
      painter
        ..paint(canvas, center - painter.size.center(Offset.zero))
        ..dispose();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MapPainter old) =>
      old.colors != colors ||
      old.labelDirection != labelDirection ||
      !listEquals(old.labels, labels);
}
