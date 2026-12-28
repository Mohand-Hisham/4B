import 'dart:convert';

import 'app_environment.dart';

/// Connection settings for one build. Contains nothing secret.
class AppConfig {
  AppConfig._(this.environment, this.supabaseUrl, this.supabasePublishableKey);

  /// Validates the settings, and refuses a server key or an unencrypted URL
  /// before the app can use it.
  ///
  /// Error messages never include the values.
  factory AppConfig.parse({
    required AppEnvironment environment,
    required String supabaseUrl,
    required String supabasePublishableKey,
  }) {
    final url = Uri.tryParse(supabaseUrl);
    if (url == null || !url.isAbsolute || url.host.isEmpty) {
      throw const FormatException('The Supabase URL is missing or invalid.');
    }
    final secure = url.scheme == 'https';
    final localDev = environment == AppEnvironment.dev && url.scheme == 'http';
    if (!secure && !localDev) {
      throw const FormatException('The Supabase URL must use HTTPS.');
    }
    if (supabasePublishableKey.isEmpty) {
      throw const FormatException('The Supabase publishable key is missing.');
    }
    if (_isServerKey(supabasePublishableKey)) {
      throw const FormatException('A server key must never be put in an app.');
    }
    return AppConfig._(environment, url, supabasePublishableKey);
  }

  final AppEnvironment environment;
  final Uri supabaseUrl;
  final String supabasePublishableKey;

  static bool _isServerKey(String key) {
    if (key.startsWith('sb_secret_')) return true;
    // Older keys are JWTs that name their role in the payload.
    final parts = key.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is! Map<String, dynamic> || payload['role'] != 'anon';
    } on FormatException {
      return true;
    }
  }
}
