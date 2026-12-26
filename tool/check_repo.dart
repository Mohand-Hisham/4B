// Checks the import rules and exact version pins for the whole repository.
// Run from the repository root: dart run tool/check_repo.dart
import 'dart:io';

import 'src/import_rules.dart';
import 'src/pin_rules.dart';

void main() {
  final listing = Process.runSync('git', [
    'ls-files',
    '--cached',
    '--others',
    '--exclude-standard',
  ]);
  if (listing.exitCode != 0) {
    stderr.writeln(listing.stderr);
    exit(2);
  }

  final problems = <String>[];
  var checked = 0;
  for (final path in (listing.stdout as String).split('\n')) {
    final check = switch (path) {
      _ when path.endsWith('.dart') => checkImports,
      _ when path.endsWith('pubspec.yaml') => checkPubspec,
      _ when path.endsWith('package.json') => checkPackageJson,
      _ when RegExp(r'^\.github/.*\.ya?ml$').hasMatch(path) => checkWorkflow,
      _ => null,
    };
    final file = File(path);
    if (check == null || !file.existsSync()) continue;
    checked++;
    problems.addAll(check(path, file.readAsStringSync()));
  }

  problems.forEach(stderr.writeln);
  stdout.writeln('Checked $checked files: ${problems.length} problem(s).');
  // Finding nothing to check means the script is broken, not that all is well.
  if (problems.isNotEmpty || checked == 0) exitCode = 1;
}
