import 'dart:convert';

import 'package:yaml/yaml.dart';

final _exact = RegExp(r'^\d+\.\d+\.\d+([-+][0-9A-Za-z.+-]+)?$');
final _commit = RegExp(r'^[0-9a-f]{40}$');

/// Every hosted dependency needs one exact version. Packages in this workspace
/// (`fourb_*`) are resolved from the repository.
List<String> checkPubspec(String path, String source) {
  final yaml = loadYaml(source) as YamlMap;
  return [
    for (final section in const [
      'dependencies',
      'dev_dependencies',
      'dependency_overrides',
    ])
      if (yaml[section] case final YamlMap dependencies)
        for (final MapEntry(:key, :value) in dependencies.entries)
          if (!_isPinnedPub('$key', value))
            '$path: $key: "$value" is not an exact version',
  ];
}

bool _isPinnedPub(String name, Object? value) => switch (value) {
  _ when name.startsWith('fourb_') => value == 'any',
  final YamlMap map => map.length == 1 && map['sdk'] == 'flutter',
  final String version => _exact.hasMatch(version),
  _ => false,
};

List<String> checkPackageJson(String path, String source) {
  final json = jsonDecode(source) as Map<String, dynamic>;
  return [
    for (final section in const [
      'dependencies',
      'devDependencies',
      'optionalDependencies',
    ])
      if (json[section] case final Map<String, dynamic> dependencies)
        for (final MapEntry(:key, :value) in dependencies.entries)
          if (value != 'workspace:*' && !_exact.hasMatch('$value'))
            '$path: $key: "$value" is not an exact version',
  ];
}

/// Actions run with access to the repository, so tags aren't enough: a tag can
/// be moved to different code, a commit can't.
List<String> checkWorkflow(String path, String source) => [
  for (final match in RegExp(
    r'^\s*(?:-\s*)?uses:\s*([^\s#]+)',
    multiLine: true,
  ).allMatches(source))
    if (match[1] case final String action
        when !action.startsWith('./') &&
            !_commit.hasMatch(action.split('@').last))
      '$path: $action is not pinned to a commit',
];
