import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class _Phone extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  LocationPermission permission = LocationPermission.whileInUse;
  var serviceOn = true;
  var asking = false;
  Position? now;
  Position? last;
  final calls = <String>[];

  @override
  Future<LocationPermission> checkPermission() async {
    calls.add('check');
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    calls.add('request');
    if (asking) throw const PermissionRequestInProgressException('busy');
    return permission;
  }

  @override
  Future<bool> isLocationServiceEnabled() async => serviceOn;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => now ?? (throw const LocationServiceDisabledException());

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async => last;

  @override
  Future<bool> openAppSettings() async {
    calls.add('app settings');
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    calls.add('location settings');
    return true;
  }
}

Position _position({double accuracy = 12, Duration age = Duration.zero}) =>
    Position(
      latitude: 1,
      longitude: 2,
      timestamp: DateTime.now().subtract(age),
      accuracy: accuracy,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  const location = GeolocatorLocation();
  late _Phone phone;
  setUp(() => GeolocatorPlatform.instance = phone = _Phone());

  test('checking never asks the person', () async {
    await location.check();
    expect(phone.calls, ['check']);
  });

  test('tells the kinds of access apart', () async {
    for (final (permission, serviceOn, access) in [
      (LocationPermission.whileInUse, true, LocationAccess.granted),
      (LocationPermission.always, true, LocationAccess.granted),
      (LocationPermission.whileInUse, false, LocationAccess.serviceOff),
      (LocationPermission.denied, true, LocationAccess.denied),
      (LocationPermission.denied, false, LocationAccess.denied),
      (LocationPermission.unableToDetermine, true, LocationAccess.denied),
      (LocationPermission.deniedForever, true, LocationAccess.blocked),
    ]) {
      phone
        ..permission = permission
        ..serviceOn = serviceOn;
      expect(await location.check(), access, reason: '$permission');
      expect(await location.request(), access, reason: '$permission');
    }
  });

  test('a second question at the same time counts as no', () async {
    phone.asking = true;
    expect(await location.request(), LocationAccess.denied);
  });

  test('gives the position with its accuracy', () async {
    phone.now = _position();
    final position = await location.current();
    expect(position!.point, const GeoPoint(1, 2));
    expect(position.accuracyM, 12);
  });

  test('falls back to a recent last position, but not to an old one', () async {
    phone.last = _position(accuracy: 40);
    expect((await location.current())!.accuracyM, 40);
    phone.last = _position(age: const Duration(minutes: 10));
    expect(await location.current(), isNull);
    phone.last = null;
    expect(await location.current(), isNull);
  });

  test('opens the settings that can help', () async {
    await location.openSettings(LocationAccess.serviceOff);
    await location.openSettings(LocationAccess.blocked);
    expect(phone.calls, ['location settings', 'app settings']);
  });
}
