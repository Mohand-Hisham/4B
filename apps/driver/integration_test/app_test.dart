// Runs on an Android device against the local stack: sign in with a test number,
// register, restart, switch language, and sign out. Also T-AUTH-2 on the device.
// Needs `pnpm db:start`, `adb reverse tcp:54321 tcp:54321` and
// --dart-define-from-file=../../.env.dev.json.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:driver/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _arabicTitle = 'أهلًا بيك يا كابتن';
const _englishTitle = 'Welcome behind the wheel';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// The network is real, so wait for the screen instead of a fixed time.
  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 150; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (finder.evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 500));
        return;
      }
    }
    fail('Did not appear: $finder');
  }

  /// The keyboard and page changes still move things, so tap only once the
  /// target can be reached.
  Future<void> tapOn(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 50; i++) {
      await tester.ensureVisible(finder);
      await tester.pump(const Duration(milliseconds: 300));
      if (finder.hitTestable().evaluate().isNotEmpty) {
        await tester.tap(finder);
        return;
      }
    }
    fail('Could not be tapped: $finder');
  }

  Future<void> tapText(WidgetTester tester, String text) =>
      tapOn(tester, find.text(text).last);

  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await closeAccountRepository();
    await app.main();
  }

  void expectDirection(WidgetTester tester, TextDirection direction) => expect(
    Directionality.of(tester.element(find.byType(StatusView))),
    direction,
  );

  testWidgets('signs in, stays signed in, and signs out', (tester) async {
    await SharedPreferencesAsync().clear();
    await const SecureSessionStorage().removePersistedSession();
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await app.main();
    await waitFor(tester, find.text('Enter your mobile number'));
    final number = Random().nextInt(100000).toString().padLeft(5, '0');
    await tester.enterText(find.byType(TextField), '010000$number');
    await tapText(tester, 'Send code');
    await waitFor(tester, find.text('Enter the code'));

    await tester.enterText(find.byType(TextField), '000000');
    await tapText(tester, 'Continue');
    await waitFor(tester, find.textContaining("isn't right"));
    await tester.enterText(find.byType(TextField), '123456');
    await tapText(tester, 'Continue');

    await waitFor(tester, find.text('Tell us about you'));
    await tester.enterText(find.byType(TextField), 'Test Person');
    await tapOn(tester, find.byType(Checkbox));
    await tapText(tester, 'Start');
    await waitFor(tester, find.text(_englishTitle));
    expect(find.text('Hi Test Person'), findsOneWidget);
    expectDirection(tester, TextDirection.ltr);

    // T-AUTH-2: nothing the app wrote contains the session in readable form.
    final session = jsonDecode(
      (await const SecureSessionStorage().accessToken())!,
    ) as Map<String, dynamic>;
    final secrets = [
      session['access_token'] as String,
      session['refresh_token'] as String,
    ];
    final data = Directory.systemTemp.parent;
    var files = 0;
    for (final file in data.listSync(recursive: true).whereType<File>()) {
      final content = latin1.decode(file.readAsBytesSync());
      files++;
      for (final secret in secrets) {
        expect(content.contains(secret), isFalse, reason: file.path);
      }
    }
    expect(files, greaterThan(0));

    await tapText(tester, 'العربية');
    await waitFor(tester, find.text(_arabicTitle));
    expectDirection(tester, TextDirection.rtl);

    // A closed app opens again signed in, in the language that was saved.
    await restart(tester);
    await waitFor(tester, find.text(_arabicTitle));
    expectDirection(tester, TextDirection.rtl);
    expect(find.text('أهلًا Test Person'), findsOneWidget);

    await tapText(tester, 'English');
    await waitFor(tester, find.text(_englishTitle));
    await tapText(tester, 'Sign out');
    await waitFor(tester, find.text('Enter your mobile number'));

    // Someone else signs in without closing the app.
    final other = Random().nextInt(100000).toString().padLeft(5, '0');
    await tester.enterText(find.byType(TextField), '010000$other');
    await tapText(tester, 'Send code');
    await waitFor(tester, find.text('Enter the code'));
    await tester.enterText(find.byType(TextField), '123456');
    await tapText(tester, 'Continue');
    await waitFor(tester, find.text('Tell us about you'));
    await tester.enterText(find.byType(TextField), 'Other Person');
    await tapOn(tester, find.byType(Checkbox));
    await tapText(tester, 'Start');
    await waitFor(tester, find.text('Hi Other Person'));
    await tapText(tester, 'Sign out');
    await waitFor(tester, find.text('Enter your mobile number'));

    await restart(tester);
    await waitFor(tester, find.text('Enter your mobile number'));
    expect(await const SecureSessionStorage().accessToken(), isNull);
    await SharedPreferencesAsync().clear();
  });
}
