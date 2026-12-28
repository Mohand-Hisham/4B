import 'package:path/path.dart' as p;

final _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);
final _conditional = RegExp(r'''if\s*\([^)]*\)\s*['"]([^'"]+)['"]''');

const _ui = [
  'flutter',
  'flutter_localizations',
  'material_ui',
  'cupertino_ui',
  'fourb_design_system',
];

/// Checks one Dart file against docs/ARCHITECTURE.md section 3.
///
/// [path] is relative to the repository root and uses forward slashes.
List<String> checkImports(String path, String source) {
  final inPackage = RegExp(r'^packages/([^/]+)/lib/').firstMatch(path)?[1];
  final inApp = RegExp(r'^apps/([^/]+)/lib/').firstMatch(path)?[1];
  if (inPackage == null && inApp == null) return const [];

  final layer = RegExp(
    r'(?:/features/[^/]+|^packages/[^/]+/lib/src)/(domain|application|presentation)/',
  ).firstMatch(path)?[1];
  final pureDart = inPackage == 'domain' || inPackage == 'core';
  final isDomain = inPackage == 'domain' || layer == 'domain';

  final problems = <String>[];
  final targets = [
    for (final match in _directive.allMatches(source)) match[1]!,
    for (final match in _conditional.allMatches(source)) match[1]!,
  ];
  for (final target in targets) {
    void reject(String reason) => problems.add('$path: $target: $reason');

    final uri = Uri.parse(target);
    final package = uri.scheme == 'package' ? uri.pathSegments.first : null;
    // The file the import points at, when it is inside this app or package.
    final local = package == null && uri.scheme.isEmpty
        ? p.posix.normalize(p.posix.join(p.posix.dirname(path), target))
        : package == inApp && inApp != null
        ? 'apps/$inApp/lib/${uri.pathSegments.skip(1).join('/')}'
        : '';

    final isUi = _ui.contains(package) || target == 'dart:ui';
    final isSupabase =
        package != null &&
        (package.startsWith('supabase') ||
            const {
              'postgrest',
              'gotrue',
              'realtime_client',
              'storage_client',
            }.contains(package));

    if (isSupabase && inPackage != 'data') {
      reject('only packages/data may import Supabase');
    }
    if (const {
          'maplibre_gl',
          'maplibre_gl_platform_interface',
          'geolocator',
        }.contains(package) &&
        inPackage != 'maps') {
      reject('only packages/maps may import the map and location libraries');
    }
    if ((pureDart || isDomain) &&
        (isUi || (package?.startsWith('flutter') ?? false))) {
      reject('domain and core must not import Flutter');
    }
    if ((isDomain || layer != null) && package == 'fourb_data') {
      reject('only main may choose the data implementation');
    }
    if (package == 'fourb_testing' && inPackage != 'testing') {
      reject('fakes must not ship');
    }
    if (layer == 'domain' &&
        RegExp('/(application|presentation)/').hasMatch(local)) {
      reject('domain must not depend on outer layers');
    }
    if (layer == 'application' && local.contains('/presentation/')) {
      reject('application must not depend on presentation');
    }
    if (inPackage != null && (package == 'rider' || package == 'driver')) {
      reject('packages must not import apps');
    }
    if (inApp != null &&
        (package == 'rider' || package == 'driver') &&
        package != inApp) {
      reject('apps must not import each other');
    }
  }
  return problems;
}
