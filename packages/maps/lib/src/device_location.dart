import 'package:fourb_domain/fourb_domain.dart';
import 'package:geolocator/geolocator.dart';

/// Reads the phone's location, only when asked and only while the app is open.
class GeolocatorLocation implements DeviceLocation {
  const GeolocatorLocation();

  static const _patience = Duration(seconds: 10);

  @override
  Future<LocationAccess> check() => _access(Geolocator.checkPermission);

  @override
  Future<LocationAccess> request() => _access(Geolocator.requestPermission);

  Future<LocationAccess> _access(
    Future<LocationPermission> Function() ask,
  ) async {
    final LocationPermission permission;
    try {
      permission = await ask();
    } on PermissionRequestInProgressException {
      return LocationAccess.denied;
    }
    return switch (permission) {
      LocationPermission.denied ||
      LocationPermission.unableToDetermine => LocationAccess.denied,
      LocationPermission.deniedForever => LocationAccess.blocked,
      LocationPermission.whileInUse || LocationPermission.always =>
        await Geolocator.isLocationServiceEnabled()
            ? LocationAccess.granted
            : LocationAccess.serviceOff,
    };
  }

  @override
  Future<DevicePosition?> current() async {
    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(timeLimit: _patience),
      );
    } on Exception {
      // Indoors a new position can take too long. The last one may still do.
      try {
        position = await Geolocator.getLastKnownPosition();
      } on Exception {
        return null;
      }
    }
    if (position == null) return null;
    return DevicePosition.from(
      point: GeoPoint(position.latitude, position.longitude),
      accuracyM: position.accuracy,
      age: DateTime.now().difference(position.timestamp),
    );
  }

  @override
  Future<void> openSettings(LocationAccess access) => switch (access) {
    LocationAccess.serviceOff => Geolocator.openLocationSettings(),
    _ => Geolocator.openAppSettings(),
  };
}
