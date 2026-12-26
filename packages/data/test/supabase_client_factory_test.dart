import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('sends requests to the api schema with the publishable key', () async {
    late http.BaseRequest sent;
    final client = createSupabaseClient(
      AppConfig.parse(
        environment: AppEnvironment.dev,
        supabaseUrl: 'http://127.0.0.1:54321',
        supabasePublishableKey: 'sb_publishable_example',
      ),
      client: MockClient((request) async {
        sent = request;
        return http.Response('[]', 200, request: request);
      }),
    );
    addTearDown(client.dispose);

    await client.from('anything').select();

    expect(sent.url.origin, 'http://127.0.0.1:54321');
    expect(sent.url.path, '/rest/v1/anything');
    expect(sent.headers['Accept-Profile'], 'api');
    expect(sent.headers['apikey'], 'sb_publishable_example');
  });
}
