// T-UI-1 for the driver home screen: RTL, LTR, 200% text and screen reader labels.
import 'package:driver/app/app.dart';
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

const _arabicTitle = 'أهلًا بيك يا كابتن';
const _englishTitle = 'Welcome behind the wheel';

void main() {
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

  testWidgets('greets the person, and signs out to the sign-in screen', (
    tester,
  ) async {
    await open(tester, device: const [Locale('en')]);
    expect(find.text('Hi Mona Ali'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your mobile number'), findsOneWidget);
    expect(find.text(_englishTitle), findsNothing);
  });

  testWidgets('switches language in the app, both ways', (tester) async {
    await open(tester, device: const [Locale('en')]);
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();
    expect(find.text(_arabicTitle), findsOneWidget);
    expect(direction(tester), TextDirection.rtl);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text(_englishTitle), findsOneWidget);
    expect(direction(tester), TextDirection.ltr);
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
    testWidgets('is accessible in $language at 200% text on a small phone', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;

      await open(tester, device: [Locale(language)]);

      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(
        tester.getSemantics(
          find.text(language == 'ar' ? _arabicTitle : _englishTitle),
        ),
        isSemantics(isHeader: true),
      );
      semantics.dispose();
    });
  }
}
