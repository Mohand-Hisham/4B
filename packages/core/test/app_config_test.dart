import 'dart:convert';

import 'package:fourb_core/fourb_core.dart';
import 'package:test/test.dart';

String jwtWithRole(String role) {
  String encode(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${encode({'alg': 'none'})}.${encode({'role': role})}.signature';
}

AppConfig parse({
  AppEnvironment environment = AppEnvironment.staging,
  String url = 'https://example.test',
  String key = 'sb_publishable_example',
}) => AppConfig.parse(
  environment: environment,
  supabaseUrl: url,
  supabasePublishableKey: key,
);

Matcher rejects(String text) => throwsA(
  isA<FormatException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  group('AppEnvironment', () {
    test('matches each flavor, and defaults to dev without one', () {
      expect(AppEnvironment.fromFlavor('dev'), AppEnvironment.dev);
      expect(AppEnvironment.fromFlavor('staging'), AppEnvironment.staging);
      expect(AppEnvironment.fromFlavor('prod'), AppEnvironment.prod);
      expect(AppEnvironment.fromFlavor(null), AppEnvironment.dev);
    });

    test('rejects an unknown flavor instead of guessing', () {
      expect(() => AppEnvironment.fromFlavor('live'), throwsArgumentError);
    });
  });

  group('AppConfig', () {
    test('accepts HTTPS with a publishable key', () {
      expect(parse().supabaseUrl, Uri.parse('https://example.test'));
    });

    test('allows plain HTTP only in dev', () {
      const local = 'http://10.0.2.2:54321';
      expect(
        parse(environment: AppEnvironment.dev, url: local).supabaseUrl.port,
        54321,
      );
      for (final environment in [AppEnvironment.staging, AppEnvironment.prod]) {
        expect(
          () => parse(environment: environment, url: local),
          rejects('HTTPS'),
        );
      }
    });

    test('rejects a missing URL, a relative URL and a missing key', () {
      expect(() => parse(url: ''), rejects('missing or invalid'));
      expect(() => parse(url: 'example.test'), rejects('missing or invalid'));
      expect(() => parse(key: ''), rejects('missing'));
    });

    test('rejects server keys in both formats', () {
      expect(() => parse(key: 'sb_secret_example'), rejects('server key'));
      expect(
        () => parse(key: jwtWithRole('service_role')),
        rejects('server key'),
      );
      expect(() => parse(key: 'a.b.c'), rejects('server key'));
      expect(parse(key: jwtWithRole('anon')), isA<AppConfig>());
    });

    test('never puts a rejected key in the error', () {
      try {
        parse(key: 'sb_secret_do_not_print');
        fail('expected a FormatException');
      } on FormatException catch (error) {
        expect('$error', isNot(contains('do_not_print')));
      }
    });
  });
}
