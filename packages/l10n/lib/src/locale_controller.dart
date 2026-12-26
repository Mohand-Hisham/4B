import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'generated/app_localizations.dart';

const _key = 'language';

/// Reads the language the user chose earlier, or null to follow the device.
/// Call this before `runApp` and pass the result to [savedLocaleProvider].
Future<Locale?> loadSavedLocale() async {
  final code = await SharedPreferencesAsync().getString(_key);
  final locale = code == null ? null : Locale(code);
  return AppLocalizations.supportedLocales.contains(locale) ? locale : null;
}

/// The language that was saved when the app started.
final savedLocaleProvider = Provider<Locale?>((ref) => null);

/// The chosen language, or null to follow the device.
final localeControllerProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);

class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() => ref.watch(savedLocaleProvider);

  /// Switches from the language on screen to the other one and remembers it.
  Future<void> switchFrom(Locale current) async {
    final next = Locale(current.languageCode == 'ar' ? 'en' : 'ar');
    state = next;
    await SharedPreferencesAsync().setString(_key, next.languageCode);
  }
}
