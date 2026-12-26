import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final phone = EgyptianMobile.tryParse('01012345678')!;

String fakeJwt() {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  final expiry = DateTime.now().add(const Duration(hours: 1));
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
      '${part({'sub': 'u', 'exp': expiry.millisecondsSinceEpoch ~/ 1000})}.c2ln';
}

final session = {
  'access_token': fakeJwt(),
  'refresh_token': 'refresh',
  'token_type': 'bearer',
  'expires_in': 3600,
  'user': {
    'id': 'u',
    'aud': 'authenticated',
    'app_metadata': <String, Object>{},
    'user_metadata': <String, Object>{},
    'created_at': '2026-01-01T00:00:00Z',
  },
};

const account = {
  'display_name': 'Mona',
  'locale': 'ar',
  'rider_status': 'active',
  'driver_status': 'draft',
  'consent_required': false,
  'terms_version': 't1',
  'privacy_version': 'p1',
};

typedef Reply = (int status, Object? body);

void main() {
  late List<http.Request> sent;

  /// Answers each path with a fixed reply. Null means the network is down.
  SupabaseAccountRepository repository(Map<String, Reply?> replies) {
    sent = [];
    final client = createSupabaseClient(
      AppConfig.parse(
        environment: AppEnvironment.dev,
        supabaseUrl: 'http://127.0.0.1:54321',
        supabasePublishableKey: 'sb_publishable_example',
      ),
      client: MockClient((request) async {
        sent.add(request);
        final reply = replies[request.url.path];
        if (reply == null) throw http.ClientException('offline');
        return http.Response(
          jsonEncode(reply.$2),
          reply.$1,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);
    return SupabaseAccountRepository(client);
  }

  const otp = '/auth/v1/otp';
  const verify = '/auth/v1/verify';
  const redeem = '/rest/v1/rpc/redeem_login_code';
  const load = '/rest/v1/rpc/get_account';
  const save = '/rest/v1/rpc/save_account';

  Future<SupabaseAccountRepository> signedIn(Map<String, Reply?> more) async {
    final result = repository({
      redeem: (200, {'token': '9876543210'}),
      verify: (200, session),
      ...more,
    });
    await result.confirmCode(phone, '777777');
    return result;
  }

  test('requests a code for the full number', () async {
    await repository({otp: (200, {})}).requestCode(phone);
    expect(jsonDecode(sent.single.body), containsPair('phone', phone.digits));
  });

  for (final (reply, failure) in <(Reply?, AccountFailure)>[
    ((429, {'code': 429, 'msg': 'rate_limited'}), AccountFailure.rateLimited),
    (
      (429, {'error_code': 'over_sms_send_rate_limit', 'msg': 'wait'}),
      AccountFailure.rateLimited,
    ),
    (
      (403, {'code': 403, 'msg': 'phone_not_supported'}),
      AccountFailure.phoneNotSupported,
    ),
    (
      (503, {'code': 503, 'msg': 'delivery_failed'}),
      AccountFailure.deliveryFailed,
    ),
    (
      (422, {'error_code': 'hook_timeout', 'msg': 'slow'}),
      AccountFailure.deliveryFailed,
    ),
    ((400, {'msg': 'something else'}), AccountFailure.unknown),
    (null, AccountFailure.network),
  ]) {
    test('requesting a code reports ${failure.name} for $reply', () async {
      await expectLater(
        repository({otp: reply}).requestCode(phone),
        throwsA(failure),
      );
    });
  }

  test('swaps the typed code for the token, then signs in', () async {
    final result = await signedIn({});
    expect(jsonDecode(sent[0].body), {'phone': phone.digits, 'code': '777777'});
    expect(sent[0].headers['Content-Profile'], 'api');
    final verified = jsonDecode(sent[1].body) as Map<String, dynamic>;
    expect(verified['token'], '9876543210');
    expect(sent[1].body, isNot(contains('777777')));
    expect(result.isSignedIn, isTrue);
  });

  test('reports wrong and expired codes, and stays signed out', () async {
    for (final (error, failure) in [
      ('code_invalid', AccountFailure.codeInvalid),
      ('code_expired', AccountFailure.codeExpired),
      ('surprise', AccountFailure.unknown),
    ]) {
      final result = repository({
        redeem: (200, {'error': error}),
      });
      await expectLater(result.confirmCode(phone, '000000'), throwsA(failure));
      expect(sent, hasLength(1));
      expect(result.isSignedIn, isFalse);
    }
  });

  test('a token that Auth refuses counts as an expired code', () async {
    final result = repository({
      redeem: (200, {'token': '9876543210'}),
      verify: (403, {'error_code': 'otp_expired', 'msg': 'expired'}),
    });
    await expectLater(
      result.confirmCode(phone, '777777'),
      throwsA(AccountFailure.codeExpired),
    );
  });

  test('reads the account', () async {
    final result = await (await signedIn({load: (200, account)})).loadAccount();
    expect(result.displayName, 'Mona');
    expect(result.riderStatus, AccountStatus.active);
    expect(result.driverStatus, AccountStatus.active);
    expect(result.termsVersion, 't1');
    expect(sent.last.headers['Authorization'], startsWith('Bearer '));
  });

  test('saves the name and the documents that were shown', () async {
    final result = await signedIn({load: (200, account), save: (200, account)});
    await result.saveAccount(
      app: AccountApp.driver,
      account: await result.loadAccount(),
      displayName: 'Mona',
      languageCode: 'en',
    );
    expect(jsonDecode(sent.last.body), {
      'app': 'driver',
      'display_name': 'Mona',
      'locale': 'en',
      'terms_version': 't1',
      'privacy_version': 'p1',
    });
  });

  for (final (message, failure) in [
    ('account_suspended', AccountFailure.suspended),
    ('invalid_name', AccountFailure.nameInvalid),
    ('document_version_outdated', AccountFailure.documentsOutdated),
    ('other', AccountFailure.unknown),
  ]) {
    test('reports $message', () async {
      final result = await signedIn({
        load: (400, {'code': 'P0001', 'message': message}),
      });
      await expectLater(result.loadAccount(), throwsA(failure));
      expect(result.isSignedIn, isTrue);
    });
  }

  for (final reply in <Reply>[
    (400, {'code': 'P0001', 'message': 'not_authenticated'}),
    (401, {'code': 'PGRST301', 'message': 'JWT invalid'}),
  ]) {
    test('signs out here when the server ended the session: $reply', () async {
      final result = await signedIn({load: reply});
      final changes = <bool>[];
      final subscription = result.signedInChanges.listen(changes.add);
      addTearDown(subscription.cancel);
      await expectLater(
        result.loadAccount(),
        throwsA(AccountFailure.sessionEnded),
      );
      await pumpEventQueue();
      expect(result.isSignedIn, isFalse);
      expect(changes.last, isFalse);
    });
  }

  test('a lost network keeps the session', () async {
    final result = await signedIn({load: null});
    await expectLater(result.loadAccount(), throwsA(AccountFailure.network));
    expect(result.isSignedIn, isTrue);
  });

  test('signs out on this device without a network', () async {
    final result = await signedIn({});
    await result.signOut();
    expect(result.isSignedIn, isFalse);
  });
}
