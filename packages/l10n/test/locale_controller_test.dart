import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('follows the device until the user chooses', () async {
    expect(await loadSavedLocale(), isNull);
    final container = ProviderContainer.test();
    expect(container.read(localeControllerProvider), isNull);
  });

  test('switches both ways and remembers the choice', () async {
    final container = ProviderContainer.test();
    final controller = container.read(localeControllerProvider.notifier);

    await controller.switchFrom(const Locale('en'));
    expect(container.read(localeControllerProvider), const Locale('ar'));
    expect(await loadSavedLocale(), const Locale('ar'));

    await controller.switchFrom(const Locale('ar'));
    expect(container.read(localeControllerProvider), const Locale('en'));
    expect(await loadSavedLocale(), const Locale('en'));
  });

  test('starts in the saved language', () {
    final container = ProviderContainer.test(
      overrides: [savedLocaleProvider.overrideWithValue(const Locale('ar'))],
    );
    expect(container.read(localeControllerProvider), const Locale('ar'));
  });

  test('ignores a saved language the app does not support', () async {
    await SharedPreferencesAsync().setString('language', 'fr');
    expect(await loadSavedLocale(), isNull);
  });

  test('English is the fallback language', () {
    expect(AppLocalizations.supportedLocales, const [
      Locale('en'),
      Locale('ar'),
    ]);
  });
}
