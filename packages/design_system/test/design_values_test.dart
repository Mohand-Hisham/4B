// T-DES-1: the colours in code are the ones recorded in docs/DESIGN.md.
import 'dart:io';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';

Map<String, Color> _roles(FourBColors c) => {
  'surface/page': c.surfacePage,
  'surface/card': c.surfaceCard,
  'surface/sheet': c.surfaceSheet,
  'surface/field': c.surfaceField,
  'surface/selected': c.surfaceSelected,
  'surface/disabled': c.surfaceDisabled,
  'brand/default': c.brandDefault,
  'brand/pressed': c.brandPressed,
  'brand/subtle': c.brandSubtle,
  'brand/on': c.brandOn,
  'text/primary': c.textPrimary,
  'text/secondary': c.textSecondary,
  'text/placeholder': c.textPlaceholder,
  'text/disabled': c.textDisabled,
  'text/brand': c.textBrand,
  'border/subtle': c.borderSubtle,
  'border/strong': c.borderStrong,
  'border/focus': c.borderFocus,
  'status/success': c.success,
  'status/success-subtle': c.successSubtle,
  'status/warning': c.warning,
  'status/warning-subtle': c.warningSubtle,
  'status/danger': c.danger,
  'status/danger-subtle': c.dangerSubtle,
  'status/info': c.info,
  'status/info-subtle': c.infoSubtle,
  'status/on': c.statusOn,
  'status/rating': c.rating,
  'map/land': c.mapLand,
  'map/road': c.mapRoad,
  'map/road-edge': c.mapRoadEdge,
  'map/water': c.mapWater,
  'map/park': c.mapPark,
  'map/route': c.mapRoute,
  'map/pickup': c.mapPickup,
};

void main() {
  final rows = [
    for (final line in File('../../docs/DESIGN.md').readAsLinesSync())
      if (line.startsWith('|'))
        [for (final cell in line.split('|')) cell.replaceAll('`', '').trim()]
            .sublist(1),
  ];

  test('every colour role matches the document in both themes', () {
    final steps = rows.firstWhere((row) => row.contains('950'));
    final palette = {
      for (final row in rows)
        if (const {
          'Hibiscus',
          'Ink',
          'Saffron',
          'Green',
          'Vermilion',
          'Blue',
        }.contains(row.first))
          for (var i = 1; i < row.length; i++)
            if (row[i].startsWith('#'))
              '${row.first.toLowerCase()}/${steps[i]}': Color(
                int.parse('FF${row[i].substring(1)}', radix: 16),
              ),
    };
    final documented = {
      for (final row in rows)
        if (RegExp(r'^(surface|brand|text|border|status|map)/')
            .hasMatch(row.first))
          row.first: row,
    };
    final light = _roles(FourBColors.light);
    final dark = _roles(FourBColors.dark);
    // The scrim is see-through, so it isn't a palette colour.
    expect(documented.keys.toSet(), {...light.keys, 'surface/scrim'});
    for (final role in light.keys) {
      expect(light[role], palette[documented[role]![1]], reason: role);
      expect(dark[role], palette[documented[role]![2]], reason: '$role, dark');
    }
  });

  test('every type style matches the document', () {
    final styles = {
      'Display': FourBType.display,
      'Fare': FourBType.fare,
      'Title/Large': FourBType.titleLarge,
      'Title/Medium': FourBType.titleMedium,
      'Title/Small': FourBType.titleSmall,
      'Body/Large': FourBType.bodyLarge,
      'Body/Medium': FourBType.bodyMedium,
      'Label/Large': FourBType.labelLarge,
      'Label/Medium': FourBType.labelMedium,
      'Caption': FourBType.caption,
    };
    final weights = {
      FontWeight.w400: 'Regular',
      FontWeight.w500: 'Medium',
      FontWeight.w600: 'SemiBold',
    };
    for (final MapEntry(key: name, value: style) in styles.entries) {
      final row = rows.firstWhere((row) => row.first == name);
      final size = style.fontSize!;
      expect(
        '${size.round()}/${(size * style.height!).round()}',
        row[1],
        reason: name,
      );
      expect(weights[style.fontWeight], row[2], reason: name);
    }
  });
}
