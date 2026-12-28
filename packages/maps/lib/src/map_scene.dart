import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:fourb_domain/fourb_domain.dart';

/// What a map shows. It names no map library, so screens don't change when the
/// library does.
@immutable
class MapScene {
  const MapScene({
    this.position,
    this.pickup,
    this.destination,
    this.route = const [],
    this.focus = const [],
    this.focusCount = 0,
  });

  /// Where the phone is.
  final GeoPoint? position;
  final GeoPoint? pickup;
  final GeoPoint? destination;
  final List<GeoPoint> route;

  /// The points to bring into view. One point goes to the centre. The camera
  /// moves when they change, or when [focusCount] does.
  final List<GeoPoint> focus;
  final int focusCount;

  bool sameFocus(MapScene other) =>
      focusCount == other.focusCount && listEquals(focus, other.focus);

  bool sameContent(MapScene other) =>
      position == other.position &&
      pickup == other.pickup &&
      destination == other.destination &&
      listEquals(route, other.route);
}

/// Builds a map. Tests replace it, because a real map needs a phone.
///
/// `onMoved` gets the new centre after a person moved the map, and never after
/// the app did.
typedef MapViewBuilder = Widget Function(
  BuildContext context,
  MapScene scene, {
  ValueChanged<GeoPoint>? onMoved,
});
