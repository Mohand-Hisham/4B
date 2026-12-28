// Runs on a real Android emulator: the app opens, switches between Arabic and
// English, and starts again in the language that was saved on the device.
import 'package:driver/main.dart' as app;
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _arabicTitle = 'أهلًا بيك يا كابتن';
const _englishTitle = 'Welcome behind the wheel';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await app.main();
    await tester.pumpAndSettle();
  }

  void expectLanguage(WidgetTester tester, String title, TextDirection side) {
    expect(find.text(title), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(StatusView))), side);
  }

  testWidgets('opens in English and Arabic and remembers the choice', (
    tester,
  ) async {
    await SharedPreferencesAsync().clear();
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'US')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await start(tester);
    expectLanguage(tester, _englishTitle, TextDirection.ltr);

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expectLanguage(tester, _arabicTitle, TextDirection.rtl);

    await start(tester);
    expectLanguage(tester, _arabicTitle, TextDirection.rtl);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expectLanguage(tester, _englishTitle, TextDirection.ltr);
    await SharedPreferencesAsync().clear();
  });
}
