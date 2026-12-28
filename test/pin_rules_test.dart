import 'package:test/test.dart';

import '../tool/src/pin_rules.dart';

void main() {
  test('pubspec: accepts exact versions, SDK and workspace packages', () {
    const source = '''
dependencies:
  flutter:
    sdk: flutter
  go_router: 18.2.1
  fourb_core: any
dev_dependencies:
  test: 1.0.0-dev.2
''';
    expect(checkPubspec('pubspec.yaml', source), isEmpty);
  });

  test('pubspec: rejects ranges, any, git and path dependencies', () {
    for (final value in [
      '^1.2.3',
      'any',
      '">=1.0.0 <2.0.0"',
      '',
      '{git: "https://example.test/a.git"}',
      '{path: ../a}',
    ]) {
      expect(
        checkPubspec('pubspec.yaml', 'dependencies:\n  a: $value\n'),
        hasLength(1),
        reason: value,
      );
    }
  });

  test('package.json: rejects ranges, tags and URLs', () {
    String json(String version) => '{"devDependencies": {"a": "$version"}}';
    expect(checkPackageJson('package.json', json('1.2.3')), isEmpty);
    expect(checkPackageJson('package.json', json('workspace:*')), isEmpty);
    for (final version in ['^1.2.3', '~1.2.3', 'latest', '*', '1.x', 'a/b']) {
      expect(
        checkPackageJson('package.json', json(version)),
        hasLength(1),
        reason: version,
      );
    }
  });

  test('workflows: actions must be pinned to a commit', () {
    final commit = 'a' * 40;
    expect(checkWorkflow('ci.yml', '  - uses: a/b@$commit # v1'), isEmpty);
    expect(checkWorkflow('ci.yml', '    uses: ./.github/x'), isEmpty);
    expect(checkWorkflow('ci.yml', '  - uses: a/b@v1'), hasLength(1));
    expect(checkWorkflow('ci.yml', '  - uses: a/b@main'), hasLength(1));
  });
}
