import 'package:test/test.dart';

import '../tool/src/import_rules.dart';

void main() {
  const feature = 'apps/rider/lib/features/trip';

  void rejects(String path, String target) => expect(
    checkImports(path, "import '$target';"),
    hasLength(greaterThan(0)),
    reason: '$path -> $target',
  );
  void allows(String path, String target) => expect(
    checkImports(path, "import '$target';"),
    isEmpty,
    reason: '$path -> $target',
  );

  test('domain imports neither Flutter nor Supabase', () {
    for (final path in [
      'packages/domain/lib/src/money.dart',
      '$feature/domain/trip.dart',
    ]) {
      rejects(path, 'package:flutter/widgets.dart');
      rejects(path, 'package:material_ui/material_ui.dart');
      rejects(path, 'package:flutter_riverpod/flutter_riverpod.dart');
      rejects(path, 'dart:ui');
      rejects(path, 'package:supabase_flutter/supabase_flutter.dart');
      rejects(path, 'package:postgrest/postgrest.dart');
      rejects(path, 'package:fourb_data/fourb_data.dart');
      allows(path, 'package:decimal/decimal.dart');
      allows(path, 'dart:convert');
    }
  });

  test('dependencies point inwards', () {
    rejects('$feature/domain/trip.dart', '../application/controller.dart');
    rejects('$feature/domain/trip.dart', '../presentation/screen.dart');
    rejects('$feature/application/c.dart', '../presentation/screen.dart');
    rejects(
      '$feature/application/c.dart',
      'package:rider/features/trip/presentation/screen.dart',
    );
    allows('$feature/presentation/screen.dart', '../application/c.dart');
    allows('$feature/application/c.dart', '../domain/trip.dart');
  });

  test('only packages/data imports Supabase', () {
    const supabase = 'package:supabase_flutter/supabase_flutter.dart';
    rejects('$feature/presentation/screen.dart', supabase);
    rejects('apps/driver/lib/main.dart', supabase);
    allows('packages/data/lib/src/client.dart', supabase);
  });

  test('only packages/maps imports the map and location libraries', () {
    for (final library in [
      'package:maplibre_gl/maplibre_gl.dart',
      'package:geolocator/geolocator.dart',
    ]) {
      rejects('$feature/presentation/screen.dart', library);
      rejects('packages/data/lib/src/client.dart', library);
      allows('packages/maps/lib/src/map_view.dart', library);
    }
  });

  test('packages with layers follow the same direction', () {
    const layers = 'packages/account/lib/src';
    rejects('$layers/application/c.dart', '../presentation/screen.dart');
    allows('$layers/presentation/screen.dart', '../application/c.dart');
  });

  test('fakes never ship', () {
    const fakes = 'package:fourb_testing/fourb_testing.dart';
    rejects('apps/rider/lib/main.dart', fakes);
    rejects('packages/account/lib/a.dart', fakes);
    allows('apps/rider/test/app_test.dart', fakes);
  });

  test('screens do not reach past the domain into data', () {
    const data = 'package:fourb_data/fourb_data.dart';
    rejects('$feature/presentation/screen.dart', data);
    rejects('packages/account/lib/src/application/c.dart', data);
    allows('apps/rider/lib/main.dart', data);
  });

  test('apps stay separate, and packages do not import apps', () {
    rejects('apps/rider/lib/main.dart', 'package:driver/main.dart');
    rejects('packages/l10n/lib/a.dart', 'package:rider/main.dart');
    allows('apps/rider/lib/main.dart', 'package:rider/app/app.dart');
  });

  test('reads exports and conditional imports, and skips test files', () {
    const path = 'packages/domain/lib/a.dart';
    expect(checkImports(path, "export 'dart:ui';"), isNotEmpty);
    expect(
      checkImports(
        path,
        "import 'a.dart'\n    if (dart.library.ui) 'dart:ui';",
      ),
      isNotEmpty,
    );
    expect(
      checkImports('packages/domain/test/a.dart', "import 'dart:ui';"),
      isEmpty,
    );
  });
}
