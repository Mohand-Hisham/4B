import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:http/http.dart' as http;

/// OpenFreeMap's Liberty style. It needs no key.
final _address = Uri.https('tiles.openfreemap.org', '/styles/liberty');

/// `#rrggbb`, the form that map styles use.
String hexColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// How much larger names are than in the original, which is hard to read on a
/// phone.
const _largerText = 2;

/// Adds [_largerText] to a size, or to the sizes of `interpolate`: those come
/// after the zoom levels, from the fifth value on.
Object? _larger(Object? size) => switch (size) {
  final num size => size + _largerText,
  ['interpolate', ...] => [
    for (final (i, part) in (size as List).indexed)
      i > 3 && i.isEven ? _larger(part) : part,
  ],
  _ => size,
};

/// Turns the Liberty style into the 4B map: names in the language of the app,
/// larger and darker, streets with a clear edge, and flat buildings. It leaves
/// out the relief, road shields and buildings in 3D.
Map<String, Object?> brandedMapStyle(
  Map<String, dynamic> style, {
  required FourBColors colors,
  required String languageCode,
}) {
  Map<String, Object?>? restyle(Map<String, dynamic> layer) {
    final id = layer['id'] as String;
    final paint = {...?(layer['paint'] as Map<String, dynamic>?)};
    switch (layer['type']) {
      case 'raster' || 'fill-extrusion':
        return null;
      case 'fill' when layer['source-layer'] == 'building':
        // The original goes on in 3D from this zoom.
        return {...layer}..remove('maxzoom');
      case 'line' when id.contains('minor') && id.contains('casing'):
        return {
          ...layer,
          'paint': {
            ...paint,
            // Further out, a small street is nothing but its edge, and a dark
            // one would hide everything else.
            'line-color': [
              'interpolate',
              ['linear'],
              ['zoom'],
              14,
              ?paint['line-color'],
              15,
              hexColor(colors.mapRoadEdge),
            ],
          },
        };
      case 'symbol' when id.contains('shield'):
        return null;
      case 'symbol':
        final layout = {...?(layer['layout'] as Map<String, dynamic>?)};
        if (!layout.containsKey('text-field')) return layer;
        return {
          ...layer,
          'layout': {
            ...layout,
            'text-field': [
              'coalesce',
              ['get', 'name:$languageCode'],
              ['get', 'name'],
            ],
            'text-size': ?_larger(layout['text-size']),
          },
          'paint': {
            'text-color': hexColor(colors.textPrimary),
            'text-halo-color': hexColor(colors.surfaceSheet),
            'text-halo-width': 1.5,
          },
        };
      default:
        return layer;
    }
  }

  final layers = [
    for (final layer in (style['layers'] as List).cast<Map<String, dynamic>>())
      ?restyle(layer),
  ];
  final used = {for (final layer in layers) layer['source']};
  return {
    'version': 8,
    'glyphs': ?style['glyphs'],
    'sprite': ?style['sprite'],
    'sources': {
      for (final MapEntry(:key, :value)
          in (style['sources'] as Map<String, dynamic>).entries)
        if (used.contains(key)) key: value,
    },
    'layers': layers,
  };
}

/// Loads the map style once, and draws it for each language.
class MapStyleLoader {
  MapStyleLoader({this.client});

  /// Only for tests.
  final http.Client? client;
  Map<String, dynamic>? _style;

  /// Null while there is no connection. The next call tries again.
  Future<String?> load({
    required FourBColors colors,
    required String languageCode,
  }) async {
    try {
      final get = client?.get ?? http.get;
      _style ??= await () async {
        final response = await get(_address)
            .timeout(const Duration(seconds: 10));
        return response.statusCode == 200
            ? jsonDecode(utf8.decode(response.bodyBytes))
                  as Map<String, dynamic>
            : null;
      }();
      final style = _style;
      return style == null
          ? null
          : jsonEncode(
              brandedMapStyle(
                style,
                colors: colors,
                languageCode: languageCode,
              ),
            );
    } on Exception {
      return null;
      // ignore: avoid_catching_errors, a style with another shape than expected
    } on TypeError {
      _style = null;
      return null;
    }
  }

  /// A map without streets, so the route and the pins still show.
  static String empty(FourBColors colors) => jsonEncode({
    'version': 8,
    'sources': <String, Object>{},
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': hexColor(colors.mapLand)},
      },
    ],
  });
}
