// RID-1, RID-2 and RID-13: what the app sends, what it reads, and how it fails.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

typedef Reply = (int status, Object? body);

const _maadi = GeoPoint(29.9602, 31.2569);
const _tahrir = GeoPoint(30.0444, 31.2357);

void main() {
  late http.Request sent;

  /// Answers every request with [reply]. Null means the network is down.
  SupabaseRideRepository repository(Reply? reply) {
    final client = createSupabaseClient(
      AppConfig.parse(
        environment: AppEnvironment.dev,
        supabaseUrl: 'http://127.0.0.1:54321',
        supabasePublishableKey: 'sb_publishable_example',
      ),
      client: MockClient((request) async {
        sent = request;
        if (reply == null) throw http.ClientException('offline');
        return http.Response(
          jsonEncode(reply.$2),
          reply.$1,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabaseRideRepository(client);
  }

  Object? body() => jsonDecode(sent.body);

  const found = {
    'places': [
      {
        'place_id': '51ab',
        'name': 'ميدان التحرير',
        'address': 'القاهرة',
        'lat': 30,
        'lon': 31.2357,
        'in_area': false,
      },
    ],
  };

  test('searches near the rider', () async {
    final places = await repository((200, found))
        .search('تحر', languageCode: 'ar', near: _maadi);
    expect(sent.url.path, '/functions/v1/places-search');
    expect(body(), {
      'action': 'search',
      'text': 'تحر',
      'language': 'ar',
      'near': {'lat': 29.9602, 'lon': 31.2569},
    });
    final place = places.single;
    expect((place.id, place.name), ('51ab', 'ميدان التحرير'));
    expect(place.point, const GeoPoint(30, 31.2357));
    expect(place.inArea, isFalse);

    expect(
      await repository((200, {'places': <Object>[]}))
          .search('x', languageCode: 'en'),
      isEmpty,
    );
    expect(body(), isNot(contains('near')));
  });

  test('describes a pin', () async {
    final place = await repository((200, found))
        .describe(_maadi, languageCode: 'en');
    expect(body(), {
      'action': 'reverse',
      'lat': 29.9602,
      'lon': 31.2569,
      'language': 'en',
    });
    expect(place.address, 'القاهرة');
  });

  test('reads and changes saved places', () async {
    const saved = [
      {
        'id': 'p1',
        'kind': 'other',
        'name': 'Gym',
        'address': 'Road 233, Maadi',
        'place_id': null,
        'lat': 29.9602,
        'lon': 31.2569,
        'in_area': true,
      },
    ];
    final loaded = (await repository((200, saved)).loadSavedPlaces()).single;
    expect(sent.url.path, '/rest/v1/rpc/get_saved_places');
    expect((loaded.kind, loaded.name), (SavedPlaceKind.other, 'Gym'));
    expect((loaded.place.name, loaded.place.address), ('Road 233, Maadi', ''));

    await repository((200, saved)).savePlace(
      kind: SavedPlaceKind.other,
      id: 'p1',
      name: 'Gym',
      place: const Place(
        name: 'Road 233',
        address: 'Maadi',
        point: _maadi,
        inArea: true,
      ),
    );
    expect(sent.url.path, '/rest/v1/rpc/save_place');
    expect(body(), {
      'id': 'p1',
      'kind': 'other',
      'name': 'Gym',
      'address': 'Road 233, Maadi',
      'place_id': null,
      'lat': 29.9602,
      'lon': 31.2569,
    });
    await repository((200, saved))
        .savePlace(kind: SavedPlaceKind.home, place: loaded.place);
    expect((body()! as Map)['address'], 'Road 233, Maadi');

    expect(await repository((200, <Object>[])).deletePlace('p1'), isEmpty);
    expect(body(), {'id': 'p1'});
  });

  test('sends two points for a price, and reads exact amounts', () async {
    final quotes = await repository((
      200,
      {
        'options': [
          {'id': 'q1', 'vehicle_type': 'economy', 'fare': '85.00'},
          {'id': 'q2', 'vehicle_type': 'motorbike', 'fare': '45.00'},
        ],
        'valid_seconds': 300,
        'distance_m': 11309,
        'duration_s': 2689,
        'route': [
          [29.9602, 31.2569],
          [30.0444, 31.2357],
        ],
      },
    )).quote(pickup: _maadi, destination: _tahrir);
    expect(sent.url.path, '/functions/v1/quote-fare');
    expect(body(), {
      'pickup': {'lat': 29.9602, 'lon': 31.2569},
      'destination': {'lat': 30.0444, 'lon': 31.2357},
    });
    expect(quotes.options.map((o) => (o.quoteId, o.type, '${o.fare}')), [
      ('q1', VehicleType.economy, '85.00'),
      ('q2', VehicleType.motorbike, '45.00'),
    ]);
    expect(quotes.route, [_maadi, _tahrir]);
    expect(quotes.validFor, const Duration(minutes: 5));
  });

  test('translates every failure', () async {
    Future<void> fails(Reply? reply, RideFailure failure) => expectLater(
      repository(reply).quote(pickup: _maadi, destination: _tahrir),
      throwsA(failure),
    );
    for (final (status, code, failure) in [
      (422, 'pickup_outside_area', RideFailure.pickupOutsideArea),
      (422, 'destination_outside_area', RideFailure.destinationOutsideArea),
      (422, 'places_too_close', RideFailure.placesTooClose),
      (422, 'no_route', RideFailure.noRoute),
      (422, 'no_prices', RideFailure.noPrices),
      (429, 'rate_limited', RideFailure.rateLimited),
      (403, 'account_suspended', RideFailure.suspended),
      (503, 'unavailable', RideFailure.unavailable),
      (401, 'not_authenticated', RideFailure.sessionEnded),
      (400, 'invalid_input', RideFailure.unknown),
    ]) {
      await fails((status, {'error': code}), failure);
    }
    await fails(null, RideFailure.network);
    await fails((200, {'options': 5}), RideFailure.unknown);
    // A number could have been rounded on the way.
    await fails((
      200,
      {
        'options': [
          {'id': 'q', 'vehicle_type': 'economy', 'fare': 85.0},
        ],
        'valid_seconds': 300,
        'route': <Object>[],
      },
    ), RideFailure.unknown);

    for (final (code, failure) in [
      ('invalid_name', RideFailure.nameInvalid),
      ('place_limit', RideFailure.placeLimit),
      ('place_not_found', RideFailure.placeNotFound),
    ]) {
      await expectLater(
        repository((400, {'code': 'P0001', 'message': code})).loadSavedPlaces(),
        throwsA(failure),
      );
    }
  });
}
