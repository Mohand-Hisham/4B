import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'theme';

/// Reads the theme the user chose earlier. Follows the device without one.
/// Call this before `runApp` and pass the result to [savedThemeModeProvider].
Future<ThemeMode> loadSavedThemeMode() async =>
    switch (await SharedPreferencesAsync().getString(_key)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

/// The theme that was saved when the app started.
final savedThemeModeProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

final themeModeControllerProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(savedThemeModeProvider);

  /// Changes the theme and remembers it.
  Future<void> choose({required bool dark}) async {
    state = dark ? ThemeMode.dark : ThemeMode.light;
    await SharedPreferencesAsync().setString(_key, state.name);
  }
}
