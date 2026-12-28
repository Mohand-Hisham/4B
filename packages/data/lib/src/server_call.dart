import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs [action], and turns every error into the app's own kind through
/// [failure]. It gets the server's error code, or `network`, `unknown` or
/// `not_authenticated`.
///
/// The original error is never passed on: its text can contain an address, a
/// path or a token. A refused session is also ended on this device, so the app
/// shows the sign-in screen.
Future<T> callServer<T>(
  SupabaseClient client,
  Future<T> Function() action, {
  required Duration patience,
  required Exception Function(String code) failure,
}) async {
  final String code;
  try {
    return await action().timeout(patience);
  } on PostgrestException catch (error) {
    // PGRST3xx: the access token was refused.
    code = error.code?.startsWith('PGRST3') ?? false
        ? 'not_authenticated'
        : error.message;
  } on FunctionException catch (error) {
    code = switch (error) {
      FunctionsFetchException() => 'network',
      FunctionException(status: 401) => 'not_authenticated',
      FunctionException(details: {'error': final String code}) => code,
      _ => 'unknown',
    };
  } on StorageException catch (error) {
    // Without a numeric status, no answer arrived at all.
    code = int.tryParse(error.statusCode ?? '') == null ? 'network' : 'unknown';
  } on AuthRetryableFetchException {
    code = 'network';
  } on AuthException {
    code = 'not_authenticated';
  } on FormatException {
    code = 'unknown';
  } on Exception {
    code = 'network';
    // ignore: avoid_catching_errors, an answer with another shape than expected
  } on Error {
    code = 'unknown';
  }
  if (code == 'not_authenticated') {
    try {
      await client.auth.signOut();
    } on AuthException {
      // Already ended. This device is signed out either way.
    }
  }
  throw failure(code);
}
