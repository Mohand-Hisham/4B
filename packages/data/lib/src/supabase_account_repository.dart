import 'package:fourb_domain/fourb_domain.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseAccountRepository implements AccountRepository {
  SupabaseAccountRepository(this._client);

  final SupabaseClient _client;

  @override
  bool get isSignedIn => _client.auth.currentSession != null;

  @override
  EgyptianMobile? get phone =>
      EgyptianMobile.tryParse(_client.auth.currentUser?.phone ?? '');

  @override
  Stream<bool> get signedInChanges => _client.auth.onAuthStateChange
      // A failed refresh arrives as an error. It isn't a sign-out.
      .handleError((Object _) {})
      .map((state) => state.session != null)
      .distinct();

  @override
  Future<void> requestCode(EgyptianMobile phone) =>
      _guard(() => _client.auth.signInWithOtp(phone: phone.digits));

  @override
  Future<void> confirmCode(EgyptianMobile phone, String code) =>
      _guard(() async {
        // The typed code only works here, where attempts are counted. What comes back
        // is the one-time token that Supabase Auth accepts.
        final result = await _call('redeem_login_code', {
          'phone': phone.digits,
          'code': code,
        });
        final token = result['token'];
        if (token is! String) throw _failure('${result['error']}');
        try {
          await _client.auth.verifyOTP(
            phone: phone.digits,
            token: token,
            type: OtpType.sms,
          );
        } on AuthRetryableFetchException {
          rethrow;
        } on AuthException {
          throw AccountFailure.codeExpired;
        }
      });

  @override
  Future<Account> loadAccount() =>
      _guard(() async => _account(await _call('get_account')));

  @override
  Future<Account> saveAccount({
    required AccountApp app,
    required Account account,
    required String displayName,
    required String languageCode,
  }) => _guard(
    () async => _account(
      await _call('save_account', {
        'app': app.name,
        'display_name': displayName,
        'locale': languageCode,
        'terms_version': account.termsVersion,
        'privacy_version': account.privacyVersion,
      }),
    ),
  );

  @override
  Future<void> signOut() async {
    try {
      // Removes the session here first, then tells the server.
      await _client.auth.signOut();
    } on AuthException {
      // Offline, or already ended. Either way this device is signed out.
    }
  }

  Future<Map<String, dynamic>> _call(
    String function, [
    Map<String, dynamic>? parameters,
  ]) => _client.rpc<Map<String, dynamic>>(function, params: parameters);

  /// Turns every error into an [AccountFailure], and never keeps the original
  /// text, which can contain an address or a phone number.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AccountFailure {
      rethrow;
    } on PostgrestException catch (error) {
      // PGRST3xx: the access token was refused.
      final refused = error.code?.startsWith('PGRST3') ?? false;
      final failure = refused
          ? AccountFailure.sessionEnded
          : _failure(error.message);
      if (failure == AccountFailure.sessionEnded) await signOut();
      throw failure;
    } on AuthRetryableFetchException catch (error) {
      // Without a status, no answer arrived at all.
      throw error.statusCode == null
          ? AccountFailure.network
          : AccountFailure.deliveryFailed;
    } on AuthException catch (error) {
      if (error.statusCode == '429') throw AccountFailure.rateLimited;
      // Supabase Auth gave up waiting for the function that sends the code.
      if (error.code?.startsWith('hook_timeout') ?? false) {
        throw AccountFailure.deliveryFailed;
      }
      throw _failure(error.message);
    } on Exception {
      throw AccountFailure.network;
    }
  }

  static AccountFailure _failure(String code) => switch (code) {
    'code_invalid' => AccountFailure.codeInvalid,
    'code_expired' => AccountFailure.codeExpired,
    'rate_limited' => AccountFailure.rateLimited,
    'phone_not_supported' => AccountFailure.phoneNotSupported,
    'invalid_name' => AccountFailure.nameInvalid,
    'document_version_outdated' => AccountFailure.documentsOutdated,
    'account_suspended' => AccountFailure.suspended,
    'not_authenticated' => AccountFailure.sessionEnded,
    _ => AccountFailure.unknown,
  };

  static Account _account(Map<String, dynamic> json) => Account(
    displayName: json['display_name'] as String?,
    riderStatus: _status(json['rider_status'] as String?),
    driverStatus: _status(json['driver_status'] as String?),
    consentRequired: json['consent_required'] as bool,
    termsVersion: json['terms_version'] as String,
    privacyVersion: json['privacy_version'] as String,
  );

  static AccountStatus? _status(String? status) => switch (status) {
    null => null,
    'suspended' => AccountStatus.suspended,
    _ => AccountStatus.active,
  };
}
