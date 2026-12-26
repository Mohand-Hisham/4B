import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Map<String, String> strings(String path) {
  final json =
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final MapEntry(:key, :value) in json.entries)
      if (!key.startsWith('@')) key: value as String,
  };
}

void main() {
  for (final (name, en, ar) in [
    ('app', 'lib/l10n/app_en.arb', 'lib/l10n/app_ar.arb'),
    ('web', 'web/en.json', 'web/ar.json'),
  ]) {
    test('$name text exists in both languages', () {
      final english = strings(en);
      final arabic = strings(ar);
      expect(arabic.keys.toSet(), english.keys.toSet());
      for (final text in [...english.values, ...arabic.values]) {
        expect(text.trim(), isNotEmpty);
      }
    });
  }
}
