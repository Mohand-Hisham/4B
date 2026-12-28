import 'package:fourb_domain/fourb_domain.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'server_call.dart';

class SupabaseRideRepository implements RideRepository {
  SupabaseRideRepository(
    this._client, {
    this.patience = const Duration(seconds: 15),
  });

  final SupabaseClient _client;
  final Duration patience;

  @override
  Future<List<Place>> search(
    String text, {
    required String languageCode,
    GeoPoint? near,
  }) => _findPlaces({
    'action': 'search',
    'text': text,
    'language': languageCode,
    if (near != null) 'near': _json(near),
  });

  @override
  Future<Place> describe(
    GeoPoint point, {
    required String languageCode,
  }) async => (await _findPlaces({
    'action': 'reverse',
    ..._json(point),
    'language': languageCode,
  })).single;

  Future<List<Place>> _findPlaces(Map<String, Object> question) =>
      _guard(() async {
        final answer = await _invoke('places-search', question);
        return [
          for (final json
              in (answer['places'] as List).cast<Map<String, dynamic>>())
            Place(
              id: json['place_id'] as String?,
              name: json['name'] as String,
              address: json['address'] as String,
              point: _point(json['lat'], json['lon']),
              inArea: json['in_area'] as bool,
            ),
        ];
      });

  @override
  Future<List<SavedPlace>> loadSavedPlaces() =>
      _savedPlaces('get_saved_places');

  @override
  Future<List<SavedPlace>> savePlace({
    required SavedPlaceKind kind,
    required Place place,
    String? id,
    String? name,
  }) => _savedPlaces('save_place', {
    'id': id,
    'kind': kind.name,
    'name': name,
    'address': place.fullAddress,
    'place_id': place.id,
    ..._json(place.point),
  });

  @override
  Future<List<SavedPlace>> deletePlace(String id) =>
      _savedPlaces('delete_place', {'id': id});

  Future<List<SavedPlace>> _savedPlaces(
    String function, [
    Map<String, Object?>? parameters,
  ]) => _guard(() async {
    final answer = await _client.rpc<List<dynamic>>(
      function,
      params: parameters,
    );
    return [
      for (final json in answer.cast<Map<String, dynamic>>())
        SavedPlace(
          id: json['id'] as String,
          kind: SavedPlaceKind.values.byName(json['kind'] as String),
          name: json['name'] as String?,
          place: Place(
            id: json['place_id'] as String?,
            name: json['address'] as String,
            address: '',
            point: _point(json['lat'], json['lon']),
            inArea: json['in_area'] as bool,
          ),
        ),
    ];
  });

  @override
  Future<FareQuotes> quote({
    required GeoPoint pickup,
    required GeoPoint destination,
  }) => _guard(() async {
    final answer = await _invoke('quote-fare', {
      'pickup': _json(pickup),
      'destination': _json(destination),
    });
    return FareQuotes(
      options: [
        for (final json
            in (answer['options'] as List).cast<Map<String, dynamic>>())
          RideOption(
            quoteId: json['id'] as String,
            type: VehicleType.values.byName(json['vehicle_type'] as String),
            fare: Money.parse(json['fare'] as String),
          ),
      ],
      route: [
        for (final point in (answer['route'] as List).cast<List<dynamic>>())
          _point(point[0], point[1]),
      ],
      validFor: Duration(seconds: answer['valid_seconds'] as int),
    );
  });

  Future<Map<String, dynamic>> _invoke(
    String function,
    Map<String, Object> body,
  ) async =>
      (await _client.functions.invoke(function, body: body)).data
          as Map<String, dynamic>;

  Future<T> _guard<T>(Future<T> Function() action) =>
      callServer(_client, action, patience: patience, failure: _failure);

  static RideFailure _failure(String code) => switch (code) {
    'pickup_outside_area' => RideFailure.pickupOutsideArea,
    'destination_outside_area' => RideFailure.destinationOutsideArea,
    'places_too_close' => RideFailure.placesTooClose,
    'no_route' => RideFailure.noRoute,
    'no_prices' => RideFailure.noPrices,
    'invalid_name' => RideFailure.nameInvalid,
    'place_limit' => RideFailure.placeLimit,
    'place_not_found' => RideFailure.placeNotFound,
    'rate_limited' => RideFailure.rateLimited,
    'account_suspended' => RideFailure.suspended,
    'not_authenticated' => RideFailure.sessionEnded,
    'network' => RideFailure.network,
    'unavailable' => RideFailure.unavailable,
    _ => RideFailure.unknown,
  };

  static Map<String, double> _json(GeoPoint point) => {
    'lat': point.latitude,
    'lon': point.longitude,
  };

  static GeoPoint _point(Object? latitude, Object? longitude) =>
      GeoPoint((latitude! as num).toDouble(), (longitude! as num).toDouble());
}
