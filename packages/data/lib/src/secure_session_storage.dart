import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps the session in Android Keystore or iOS Keychain backed storage.
///
/// If the key is lost, for example after a device restore, the session can't be
/// read any more. It is then removed, and the person signs in again.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();

  static const _key = 'session';
  static const _storage = FlutterSecureStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      await removePersistedSession();
      return null;
    }
  }

  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _key, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _storage.delete(key: _key);
}
