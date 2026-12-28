import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:http/http.dart' as http;

/// OpenFreeMap's Liberty style. It needs no key.
final _address = Uri.https('tiles.openfreemap.org', '/styles/liberty');

/// `#rrggbb`, the form that map styles use.
String hexColor(Color color) =>
    '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Turns the Liberty style into the 4B map: the colour roles from
/// docs/DESIGN.md, the language of the app, and only what helps to find a way.
///
/// It goes by what a layer draws and not by its name, so a new layer upstream
/// is either recognised or left out, and never appears in the wrong colour.
Map<String, Object?> brandedMapStyle(
  Map<String, dynamic> style, {
  required FourBColors colors,
  required String languageCode,
}) {
  final land = hexColor(colors.mapLand);
  final road = hexColor(colors.mapRoad);
  final water = hexColor(colors.mapWater);
  final park = hexColor(colors.mapPark);
  final label = hexColor(colors.textSecondary);
  final line = hexColor(colors.borderSubtle);

  Map<String, Object?>? restyle(Map<String, dynamic> layer) {
    final id = layer['id'] as String;
    final kind = layer['source-layer'];
    Map<String, Object?> paint(Map<String, Object?> paint) => {
      ...layer,
      'paint': paint,
    };
    // Keeps how wide a line is at each zoom.
    Map<String, Object?> stroke(String color) => paint({
      'line-color': color,
      'line-width': ?(layer['paint'] as Map?)?['line-width'],
    });

    switch (layer['type']) {
      case 'background':
        return paint({'background-color': land});
      case 'fill':
        final color = switch (kind) {
          'water' => water,
          'park' => park,
          'landcover' when id.contains('wood') || id.contains('grass') => park,
          _ => null,
        };
        return color == null ? null : paint({'fill-color': color});
      case 'line':
        return switch (kind) {
          'waterway' => stroke(water),
          // The frames draw roads without an outline.
          'transportation' when id.contains('casing') => null,
          'transportation' when id.contains('rail') =>
            id.contains('hatching') ? null : stroke(line),
          'transportation' => stroke(road),
          'boundary' => stroke(line),
          _ => null,
        };
      case 'symbol':
        const labelled = {
          'place',
          'water_name',
          'waterway',
          'transportation_name',
          'aerodrome_label',
        };
        if (!labelled.contains(kind) || id.contains('shield')) return null;
        final layout = {...?(layer['layout'] as Map<String, dynamic>?)}
          ..removeWhere((key, _) => key.startsWith('icon-'));
        return {
          ...layer,
          'layout': {
            ...layout,
            'text-field': [
              'coalesce',
              ['get', 'name:$languageCode'],
              ['get', 'name'],
            ],
          },
          'paint': {
            'text-color': label,
            'text-halo-color': land,
            'text-halo-width': 1.5,
          },
        };
      default:
        return null;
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
    'sources': {
      for (final MapEntry(:key, :value)
          in (style['sources'] as Map<String, dynamic>).entries)
        if (used.contains(key)) key: value,
    },
    'layers': layers,
  };
}

/// Loads the map style once, and draws it for each theme and language.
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
