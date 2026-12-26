import 'package:fourb_core/fourb_core.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Creates a client that reads and calls the `api` schema only, which is the
/// one schema the server exposes. It keeps no session: apps use
/// `openAccountRepository`.
SupabaseClient createSupabaseClient(AppConfig config, {http.Client? client}) =>
    SupabaseClient(
      config.supabaseUrl.toString(),
      config.supabasePublishableKey,
      postgrestOptions: const PostgrestClientOptions(schema: 'api'),
      httpClient: client,
    );
