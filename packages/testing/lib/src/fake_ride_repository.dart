import 'dart:async';

import 'package:fourb_domain/fourb_domain.dart';

const tahrir = Place(
  id: 'tahrir',
  name: 'Tahrir Square',
  address: 'Downtown, Cairo',
  point: GeoPoint(30.0444, 31.2357),
  inArea: true,
);
const road9 = Place(
  id: 'road9',
  name: '12 Road 9',
  address: 'Maadi, Cairo',
  point: GeoPoint(29.9602, 31.2569),
  inArea: true,
);
const ainSokhna = Place(
  id: 'sokhna',
  name: 'Ain Sokhna',
  address: 'Suez',
  point: GeoPoint(29.6, 32.3167),
  inArea: false,
);

/// Behaves like the server: it searches [places] by name, and prices any trip.
class FakeRideRepository implements RideRepository {
  FakeRideRepository({List<SavedPlace> saved = const []}) : saved = [...saved];

  static const places = [tahrir, road9, ainSokhna];

  final List<SavedPlace> saved;

  /// Thrown by the next call, once.
  RideFailure? nextFailure;

  /// While set, calls that start now wait for it.
  Completer<void>? hold;

  /// The names of the calls, with their text but never a position.
  final calls = <String>[];

  /// What `describe` answers, at the point that was asked for.
  Place described = road9;
  var _ids = 0;

  Future<void> _call(String name) async {
    calls.add(name);
    final failure = nextFailure;
    nextFailure = null;
    await hold?.future;
    if (failure != null) throw failure;
  }

  @override
  Future<List<Place>> search(
    String text, {
    required String languageCode,
    GeoPoint? near,
  }) async {
    await _call('search $text $languageCode');
    return [
      for (final place in places)
        if (place.name.toLowerCase().contains(text.toLowerCase())) place,
    ];
  }

  @override
  Future<Place> describe(GeoPoint point, {required String languageCode}) async {
    await _call('describe $languageCode');
    return Place(
      id: described.id,
      name: described.name,
      address: described.address,
      point: point,
      inArea: described.inArea,
    );
  }

  @override
  Future<List<SavedPlace>> loadSavedPlaces() async {
    await _call('loadSavedPlaces');
    return [...saved];
  }

  @override
  Future<List<SavedPlace>> savePlace({
    required SavedPlaceKind kind,
    required Place place,
    String? id,
    String? name,
  }) async {
    await _call('savePlace ${kind.name} ${name ?? '-'} ${place.name}');
    final index = saved.indexWhere(
      (other) => id == null
          ? kind != SavedPlaceKind.other && other.kind == kind
          : other.id == id,
    );
    if (id != null && index < 0) throw RideFailure.placeNotFound;
    final next = SavedPlace(
      id: index < 0 ? 'new${_ids++}' : saved[index].id,
      kind: kind,
      name: name,
      place: place,
    );
    if (index < 0) {
      saved.add(next);
    } else {
      saved[index] = next;
    }
    return [...saved];
  }

  @override
  Future<List<SavedPlace>> deletePlace(String id) async {
    await _call('deletePlace');
    saved.removeWhere((place) => place.id == id);
    return [...saved];
  }

  @override
  Future<FareQuotes> quote({
    required GeoPoint pickup,
    required GeoPoint destination,
  }) async {
    await _call('quote');
    return FareQuotes(
      options: [
        for (final (type, fare) in [
          (VehicleType.economy, '85.00'),
          (VehicleType.comfort, '120.00'),
          (VehicleType.motorbike, '45.00'),
        ])
          RideOption(
            quoteId: '${calls.length}-${type.name}',
            type: type,
            fare: Money.parse(fare),
          ),
      ],
      route: [pickup, const GeoPoint(30, 31.24), destination],
      validFor: const Duration(minutes: 5),
    );
  }
}

/// A phone at [position], or one that can't say.
class FakeDeviceLocation implements DeviceLocation {
  FakeDeviceLocation({
    this.access = LocationAccess.denied,
    this.afterRequest,
    this.position,
  });

  LocationAccess access;

  /// What the person answers when the phone asks. Null keeps [access].
  LocationAccess? afterRequest;
  DevicePosition? position;

  /// While set, looking for the position waits for it.
  Completer<void>? hold;
  final calls = <String>[];

  @override
  Future<LocationAccess> check() async => access;

  @override
  Future<LocationAccess> request() async {
    calls.add('request');
    return access = afterRequest ?? access;
  }

  @override
  Future<DevicePosition?> current() async {
    calls.add('current');
    await hold?.future;
    return position;
  }

  @override
  Future<void> openSettings(LocationAccess access) async =>
      calls.add('openSettings ${access.name}');
}
