// T-UI-1 for the driver home, account and settings screens: RTL, LTR, light, dark, 200%
// text and screen reader labels.
import 'package:driver/app/app.dart';
import 'package:driver/features/onboarding/application/driver_setup_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_testing/fourb_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _arabicTitle = 'أهلًا Mona Ali';
const _englishTitle = 'Hi Mona Ali';

void main() {
  // A tap that hits nothing would let a test pass on the wrong screen.
  WidgetController.hitTestWarningShouldBeFatal = true;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> open(
    WidgetTester tester, {
    required List<Locale> device,
    AppEnvironment environment = AppEnvironment.dev,
  }) async {
    tester.platformDispatcher.localesTestValue = device;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountAppProvider.overrideWithValue(AccountApp.driver),
          accountRepositoryProvider.overrideWithValue(
            FakeAccountRepository.ready(),
          ),
          driverRepositoryProvider.overrideWithValue(FakeDriverRepository()),
        ],
        child: DriverApp(environment: environment),
      ),
    );
    await tester.pumpAndSettle();
  }

  TextDirection direction(WidgetTester tester) =>
      Directionality.of(tester.element(find.byType(StatusView)));

  testWidgets('opens in Arabic, right to left, on an Arabic device', (
    tester,
  ) async {
    await open(tester, device: const [Locale('ar', 'EG')]);
    expect(find.text(_arabicTitle), findsOneWidget);
    expect(direction(tester), TextDirection.rtl);
  });

  testWidgets('opens in English on an English or unsupported device', (
    tester,
  ) async {
    for (final locale in const [Locale('en', 'GB'), Locale('fr', 'FR')]) {
      await open(tester, device: [locale]);
      expect(find.text(_englishTitle), findsOneWidget);
      expect(direction(tester), TextDirection.ltr);
    }
  });

  Future<void> tap(WidgetTester tester, String text) async {
    // Typing can enable a button, which shows on the next frame.
    await tester.pump();
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the account, and signs out to the welcome screen', (
    tester,
  ) async {
    await open(tester, device: const [Locale('en')]);
    await tap(tester, 'Account');
    expect(find.text('Mona Ali'), findsOneWidget);
    expect(find.text('+20 10 1234 5678'), findsOneWidget);
    await tap(tester, 'Sign out');
    expect(find.text('Continue in English'), findsOneWidget);
    expect(find.text('Mona Ali'), findsNothing);
  });

  testWidgets('the next person starts at home', (tester) async {
    await open(tester, device: const [Locale('en')]);
    await tap(tester, 'Account');
    await tap(tester, 'Sign out');
    await tap(tester, 'Continue in English');
    await tester.enterText(find.byType(TextField), '01012345678');
    await tap(tester, 'Send code');
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    await tap(tester, 'Continue');
    expect(find.text(_englishTitle), findsOneWidget);
  });

  testWidgets('switches language in settings, both ways', (tester) async {
    await open(tester, device: const [Locale('en')]);
    await tap(tester, 'Account');
    await tap(tester, 'Settings');
    await tap(tester, 'Language');
    await tap(tester, 'العربية');
    expect(find.text('الإعدادات'), findsOneWidget);
    await tester.tap(find.byTooltip('رجوع'));
    await tester.pumpAndSettle();
    await tap(tester, 'الرئيسية');
    expect(find.text(_arabicTitle), findsOneWidget);
    expect(direction(tester), TextDirection.rtl);

    await tap(tester, 'حسابي');
    await tap(tester, 'الإعدادات');
    await tap(tester, 'اللغة');
    await tap(tester, 'English');
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('follows the device theme until dark mode is changed', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await open(tester, device: const [Locale('en')]);
    await tap(tester, 'Account');
    await tap(tester, 'Settings');
    bool dark() => tester.widget<Switch>(find.byType(Switch)).value;
    expect(dark(), isTrue);
    expect(await loadSavedThemeMode(), ThemeMode.system);

    await tap(tester, 'Dark mode');
    expect(dark(), isFalse);
    expect(await loadSavedThemeMode(), ThemeMode.light);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(dark(), isTrue);
    expect(await loadSavedThemeMode(), ThemeMode.dark);
  });

  testWidgets('marks dev and staging builds, but not production', (
    tester,
  ) async {
    for (final (environment, label) in [
      (AppEnvironment.dev, 'Development build'),
      (AppEnvironment.staging, 'Staging build'),
      (AppEnvironment.prod, null),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(
        tester,
        device: const [Locale('en')],
        environment: environment,
      );
      expect(
        find.byType(EnvironmentBanner),
        label == null ? findsNothing : findsOneWidget,
      );
      if (label != null) expect(find.text(label), findsOneWidget);
    }
  });

  for (final language in ['ar', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('is accessible in $language, ${brightness.name}, '
          'at 200% text on a small phone', (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;

        Future<void> check() async {
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        final arabic = language == 'ar';
        await open(tester, device: [Locale(language)]);
        await check();
        expect(
          tester.getSemantics(find.text(arabic ? _arabicTitle : _englishTitle)),
          isSemantics(isHeader: true),
        );
        await tap(tester, arabic ? 'حسابي' : 'Account');
        await check();
        await tap(tester, arabic ? 'الإعدادات' : 'Settings');
        await check();
        await tap(tester, arabic ? 'اللغة' : 'Language');
        await check();
        semantics.dispose();
      });
    }
  }
}
