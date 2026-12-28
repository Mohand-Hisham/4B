import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:fourb_maps/src/map_style.dart' show hexColor;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _layer(
  String id,
  String type, {
  String? kind,
  String source = 'streets',
  Map<String, dynamic>? paint,
  Map<String, dynamic>? layout,
}) => {
  'id': id,
  'type': type,
  if (type != 'background') 'source': source,
  'source-layer': ?kind,
  'paint': ?paint,
  'layout': ?layout,
};

final _original = <String, dynamic>{
  'version': 8,
  'name': 'Test',
  'sprite': 'https://example.com/sprite',
  'glyphs': 'https://example.com/{fontstack}/{range}.pbf',
  'sources': {
    'streets': {'type': 'vector', 'url': 'https://example.com/tiles'},
    'photos': {'type': 'raster', 'tiles': <String>[]},
  },
  'layers': [
    _layer('background', 'background', paint: {'background-color': '#123456'}),
    _layer('photos', 'raster', source: 'photos'),
    _layer('water', 'fill', kind: 'water', paint: {'fill-color': '#123456'}),
    _layer('park', 'fill', kind: 'park'),
    _layer('park_outline', 'line', kind: 'park'),
    _layer('landcover_wood', 'fill', kind: 'landcover'),
    _layer('landcover_sand', 'fill', kind: 'landcover'),
    _layer('building', 'fill', kind: 'building'),
    _layer('building-3d', 'fill-extrusion', kind: 'building'),
    _layer('river', 'line', kind: 'waterway'),
    _layer('road_casing', 'line', kind: 'transportation'),
    _layer(
      'road',
      'line',
      kind: 'transportation',
      paint: {'line-color': '#fea', 'line-width': 7, 'line-blur': 2},
      layout: {'line-cap': 'round'},
    ),
    _layer('road_major_rail', 'line', kind: 'transportation'),
    _layer('road_major_rail_hatching', 'line', kind: 'transportation'),
    _layer('boundary', 'line', kind: 'boundary'),
    _layer('poi', 'symbol', kind: 'poi'),
    _layer('highway-shield', 'symbol', kind: 'transportation_name'),
    _layer(
      'city',
      'symbol',
      kind: 'place',
      paint: {'text-color': '#123456'},
      layout: {'text-field': '{name}', 'text-size': 14, 'icon-image': 'dot'},
    ),
    _layer('hologram', 'hologram', kind: 'place'),
    _layer('new_kind', 'fill', kind: 'something_new'),
  ],
};

void main() {
  Map<String, Map<String, dynamic>> layers(Map<String, Object?> style) => {
    for (final layer in (style['layers']! as List).cast<Map<String, dynamic>>())
      layer['id'] as String: layer,
  };

  group('brandedMapStyle', () {
    for (final (name, colors) in [
      ('light', FourBColors.light),
      ('dark', FourBColors.dark),
    ]) {
      test('draws only land, water, parks, roads and names, in $name', () {
        final style = brandedMapStyle(
          _original,
          colors: colors,
          languageCode: 'ar',
        );
        final result = layers(style);
        final painted = {
          for (final MapEntry(:key, :value) in result.entries)
            key: (value['paint'] as Map).values.first,
        };
        expect(painted, {
          'background': hexColor(colors.mapLand),
          'water': hexColor(colors.mapWater),
          'park': hexColor(colors.mapPark),
          'landcover_wood': hexColor(colors.mapPark),
          'river': hexColor(colors.mapWater),
          'road': hexColor(colors.mapRoad),
          'road_major_rail': hexColor(colors.borderSubtle),
          'boundary': hexColor(colors.borderSubtle),
          'city': hexColor(colors.textSecondary),
        });
        expect(
          (result['city']!['paint'] as Map)['text-halo-color'],
          hexColor(colors.mapLand),
        );
      });
    }

    test('keeps how wide a road is and nothing else of its paint', () {
      final road = layers(
        brandedMapStyle(
          _original,
          colors: FourBColors.light,
          languageCode: 'en',
        ),
      )['road']!;
      expect((road['paint'] as Map).keys, ['line-color', 'line-width']);
      expect((road['paint'] as Map)['line-width'], 7);
      expect(road['layout'], {'line-cap': 'round'});
    });

    test('names places in the language of the app, or else locally', () {
      for (final language in ['ar', 'en']) {
        final city = layers(
          brandedMapStyle(
            _original,
            colors: FourBColors.light,
            languageCode: language,
          ),
        )['city']!;
        expect(city['layout'], {
          'text-field': [
            'coalesce',
            ['get', 'name:$language'],
            ['get', 'name'],
          ],
          'text-size': 14,
        });
      }
    });

    test('loads no pictures and no source that nothing uses', () {
      final style = brandedMapStyle(
        _original,
        colors: FourBColors.light,
        languageCode: 'en',
      );
      expect((style['sources']! as Map).keys, ['streets']);
      expect(style['glyphs'], _original['glyphs']);
      expect(style, isNot(contains('sprite')));
    });

    test('leaves the original as it was', () {
      final before = jsonEncode(_original);
      brandedMapStyle(_original, colors: FourBColors.dark, languageCode: 'ar');
      expect(jsonEncode(_original), before);
    });
  });

  group('MapStyleLoader', () {
    Future<String?> load(MapStyleLoader loader, {String language = 'en'}) =>
        loader.load(colors: FourBColors.light, languageCode: language);
    http.Response ok() =>
        http.Response.bytes(utf8.encode(jsonEncode(_original)), 200);

    test('asks OpenFreeMap once, for every theme and language', () async {
      final asked = <Uri>[];
      final loader = MapStyleLoader(
        client: MockClient((request) async {
          asked.add(request.url);
          return ok();
        }),
      );
      expect(await load(loader), contains('name:en'));
      expect(await load(loader, language: 'ar'), contains('name:ar'));
      expect(asked, [
        Uri.parse('https://tiles.openfreemap.org/styles/liberty'),
      ]);
    });

    for (final (name, answer) in [
      ('an error', http.Response('', 503)),
      ('text that is not a style', http.Response('<html>', 200)),
      ('a list', http.Response('[]', 200)),
      ('a style without layers', http.Response('{"version":8}', 200)),
    ]) {
      test('gives nothing after $name, and tries again', () async {
        var calls = 0;
        final loader = MapStyleLoader(
          client: MockClient((_) async => calls++ == 0 ? answer : ok()),
        );
        expect(await load(loader), isNull);
        expect(await load(loader), isNotNull);
        expect(calls, 2);
      });
    }

    test('gives nothing without a connection', () async {
      final loader = MapStyleLoader(
        client: MockClient((_) async => throw http.ClientException('offline')),
      );
      expect(await load(loader), isNull);
    });

    testWidgets('stops waiting after 10 seconds', (tester) async {
      final loader = MapStyleLoader(
        client: MockClient((_) => Completer<http.Response>().future),
      );
      var done = false;
      String? result = 'waiting';
      unawaited(
        load(loader).then((style) {
          done = true;
          result = style;
        }),
      );
      await tester.pump(const Duration(seconds: 9));
      expect(done, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(done, isTrue);
      expect(result, isNull);
    });

    test('the map without streets is a valid style in the land colour', () {
      final style = jsonDecode(
        MapStyleLoader.empty(FourBColors.dark),
      ) as Map<String, dynamic>;
      expect(layers(style)['background']!['paint'], {
        'background-color': hexColor(FourBColors.dark.mapLand),
      });
    });
  });
}
