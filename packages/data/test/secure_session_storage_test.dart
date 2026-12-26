// T-AUTH-2: the session is kept in secure storage and nowhere else.
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_data/fourb_data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saves, reads and removes the session', () async {
    final values = <String, String>{};
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      values,
    );
    const storage = SecureSessionStorage();
    await storage.initialize();
    expect(await storage.hasAccessToken(), isFalse);
    await storage.persistSession('session');
    expect(values.values, ['session']);
    expect(await storage.hasAccessToken(), isTrue);
    expect(await storage.accessToken(), 'session');
    await storage.removePersistedSession();
    expect(values, isEmpty);
  });

  test(
    'an unreadable session signs the user out instead of crashing',
    () async {
      final platform = _BrokenStorage();
      FlutterSecureStoragePlatform.instance = platform;
      const storage = SecureSessionStorage();
      expect(await storage.hasAccessToken(), isFalse);
      expect(await storage.accessToken(), isNull);
      expect(platform.deleted, isTrue);
    },
  );
}

class _BrokenStorage extends TestFlutterSecureStoragePlatform {
  _BrokenStorage() : super({});

  bool deleted = false;

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) => throw PlatformException(code: 'key lost');

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => deleted = true;
}
