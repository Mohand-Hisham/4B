import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'secure_session_storage.dart';
import 'supabase_account_repository.dart';
import 'supabase_driver_repository.dart';
import 'supabase_ride_repository.dart';

/// Connects the app to Supabase and restores a saved session.
Future<AccountRepository> openAccountRepository(AppConfig config) async {
  final supabase = await Supabase.initialize(
    url: config.supabaseUrl.toString(),
    publishableKey: config.supabasePublishableKey,
    postgrestOptions: const PostgrestClientOptions(schema: 'api'),
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
      // No link ever signs anyone in, so links are never read for tokens.
      detectSessionInUri: false,
    ),
    // The library's own log may include details of auth requests.
    debug: false,
  );
  return SupabaseAccountRepository(supabase.client);
}

/// Shares the connection and the session of [openAccountRepository], which has
/// to finish first.
DriverRepository openDriverRepository() =>
    SupabaseDriverRepository(Supabase.instance.client);

/// Like [openDriverRepository], for the rider app.
RideRepository openRideRepository() =>
    SupabaseRideRepository(Supabase.instance.client);

/// Disconnects, as if the app had been closed. The saved session stays.
Future<void> closeAccountRepository() => Supabase.instance.dispose();
