import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The three marks that the design puts on a map.
enum MapMarker {
  /// Where the phone is.
  position(48),

  /// Where a trip starts.
  pickup(26),

  /// Where a trip ends.
  destination(26);

  const MapMarker(this.size);

  final double size;

  void paint(Canvas canvas, Offset center, FourBColors colors) {
    final edge = Paint()..color = colors.surfaceSheet;
    final route = Paint()..color = colors.mapRoute;
    switch (this) {
      case position:
        canvas
          ..drawCircle(
            center,
            24,
            Paint()..color = colors.mapRoute.withValues(alpha: 0.2),
          )
          ..drawCircle(center, 11, edge)
          ..drawCircle(center, 8, route);
      case pickup:
        canvas
          ..drawCircle(center, 13, edge)
          ..drawCircle(center, 11, Paint()..color = colors.mapPickup)
          ..drawCircle(center, 4, edge);
      case destination:
        void square(double side, double radius, Paint paint) =>
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(center: center, width: side, height: side),
                Radius.circular(radius),
              ),
              paint,
            );
        square(26, 8, edge);
        square(22, 6, route);
        square(8, 2, edge);
    }
  }

  /// A picture for a map library, sharp at [scale] pixels for each point.
  Future<Uint8List> toPng(FourBColors colors, double scale) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    paint(canvas, Offset(size / 2, size / 2), colors);
    final picture = recorder.endRecording();
    final pixels = (size * scale).ceil();
    final image = await picture.toImage(pixels, pixels);
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }
}

/// A mark that stays in place while the map moves under it.
class MapMarkerView extends StatelessWidget {
  const MapMarkerView(this.marker, {super.key});

  final MapMarker marker;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(marker.size),
    painter: _MarkerPainter(marker, FourBColors.of(context)),
  );
}

class _MarkerPainter extends CustomPainter {
  const _MarkerPainter(this.marker, this.colors);

  final MapMarker marker;
  final FourBColors colors;

  @override
  void paint(Canvas canvas, Size size) =>
      marker.paint(canvas, size.center(Offset.zero), colors);

  @override
  bool shouldRepaint(_MarkerPainter old) =>
      old.marker != marker || old.colors != colors;
}
