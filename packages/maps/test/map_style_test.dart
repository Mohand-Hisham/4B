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
    {
      ..._layer('building', 'fill', kind: 'building'),
      'minzoom': 13,
      'maxzoom': 14,
    },
    _layer('building-3d', 'fill-extrusion', kind: 'building'),
    _layer('river', 'line', kind: 'waterway'),
    _layer(
      'road_minor_casing',
      'line',
      kind: 'transportation',
      paint: {'line-color': '#cfcdca', 'line-width': 4},
    ),
    _layer(
      'road_casing',
      'line',
      kind: 'transportation',
      paint: {'line-color': '#e9ac77'},
    ),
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
    _layer(
      'poi',
      'symbol',
      kind: 'poi',
      layout: {
        'text-field': '{name}',
        'icon-image': 'shop',
        'text-size': [
          'interpolate',
          ['linear'],
          ['zoom'],
          13,
          12,
          14,
          13,
        ],
      },
    ),
    _layer('highway-shield', 'symbol', kind: 'transportation_name'),
    _layer(
      'city',
      'symbol',
      kind: 'place',
      paint: {'text-color': '#123456'},
      layout: {'text-field': '{name}', 'text-size': 14, 'icon-image': 'dot'},
    ),
    _layer('new_kind', 'fill', kind: 'something_new'),
  ],
};

void main() {
  Map<String, Map<String, dynamic>> layers(Map<String, Object?> style) => {
    for (final layer in (style['layers']! as List).cast<Map<String, dynamic>>())
      layer['id'] as String: layer,
  };

  group('brandedMapStyle', () {
    Map<String, Map<String, dynamic>> drawn() => layers(
      brandedMapStyle(_original, colors: FourBColors.light, languageCode: 'en'),
    );

    test(
      'keeps buildings, landmarks and road edges, and leaves out clutter',
      () {
        expect(drawn().keys, [
          'background',
          'water',
          'park',
          'park_outline',
          'landcover_wood',
          'landcover_sand',
          'building',
          'river',
          'road_minor_casing',
          'road_casing',
          'road',
          'road_major_rail',
          'road_major_rail_hatching',
          'boundary',
          'poi',
          'city',
          'new_kind',
        ]);
      },
    );

    test(
      'keeps the colours of the map, with a clear edge on small streets',
      () {
        final result = drawn();
        expect(result['water']!['paint'], {'fill-color': '#123456'});
        expect(result['road']!['paint'], {
          'line-color': '#fea',
          'line-width': 7,
          'line-blur': 2,
        });
        expect(result['road_casing']!['paint'], {'line-color': '#e9ac77'});
        expect(result['road_minor_casing']!['paint'], {
          'line-color': [
            'interpolate',
            ['linear'],
            ['zoom'],
            14,
            '#cfcdca',
            15,
            hexColor(FourBColors.light.mapRoadEdge),
          ],
          'line-width': 4,
        });
      },
    );

    test('shows flat buildings at every zoom where there are any', () {
      final building = drawn()['building']!;
      expect(building['minzoom'], 13);
      expect(building, isNot(contains('maxzoom')));
    });

    test('writes names in dark, larger text', () {
      final result = drawn();
      expect(result['city']!['paint'], {
        'text-color': hexColor(FourBColors.light.textPrimary),
        'text-halo-color': hexColor(FourBColors.light.surfaceSheet),
        'text-halo-width': 1.5,
      });
      expect((result['city']!['layout'] as Map)['text-size'], 16);
      // Only the sizes grow, and not the zoom levels before them.
      expect((result['poi']!['layout'] as Map)['text-size'], [
        'interpolate',
        ['linear'],
        ['zoom'],
        13,
        14,
        14,
        15,
      ]);
      expect((result['poi']!['layout'] as Map)['icon-image'], 'shop');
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
          'text-size': 16,
          'icon-image': 'dot',
        });
      }
    });

    test('loads the icons, and no source that nothing uses', () {
      final style = brandedMapStyle(
        _original,
        colors: FourBColors.light,
        languageCode: 'en',
      );
      expect((style['sources']! as Map).keys, ['streets']);
      expect(style['glyphs'], _original['glyphs']);
      expect(style['sprite'], _original['sprite']);
    });

    test('leaves the original as it was', () {
      final before = jsonEncode(_original);
      brandedMapStyle(_original, colors: FourBColors.light, languageCode: 'ar');
      expect(jsonEncode(_original), before);
    });
  });

  group('MapStyleLoader', () {
    Future<String?> load(MapStyleLoader loader, {String language = 'en'}) =>
        loader.load(colors: FourBColors.light, languageCode: language);
    http.Response ok() =>
        http.Response.bytes(utf8.encode(jsonEncode(_original)), 200);

    test('asks OpenFreeMap once, for every language', () async {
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
        MapStyleLoader.empty(FourBColors.light),
      ) as Map<String, dynamic>;
      expect(layers(style)['background']!['paint'], {
        'background-color': hexColor(FourBColors.light.mapLand),
      });
    });
  });
}
