// ACC-1, ACC-2 and ACC-5 on screen, and T-UI-1 for every screen added in Phase 1.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:fourb_testing/fourb_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _TestApp extends ConsumerWidget {
  const _TestApp({this.environment = AppEnvironment.dev});

  final AppEnvironment environment;

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    theme: FourBTheme.light(),
    darkTheme: FourBTheme.dark(),
    locale: ref.watch(localeControllerProvider),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: AccountGate(
      environment: environment,
      child: const Scaffold(body: Text('HOME')),
    ),
  );
}

void main() {
  // A tap that hits nothing would let a test pass on the wrong screen.
  WidgetController.hitTestWarningShouldBeFatal = true;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  Future<void> open(
    WidgetTester tester,
    FakeAccountRepository repository, {
    AccountApp app = AccountApp.rider,
    String language = 'en',
    AppEnvironment environment = AppEnvironment.dev,
    bool settle = true,
  }) async {
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountRepositoryProvider.overrideWithValue(repository),
          accountAppProvider.overrideWithValue(app),
        ],
        child: _TestApp(environment: environment),
      ),
    );
    // A loading spinner never settles.
    await (settle ? tester.pumpAndSettle() : tester.pump());
  }

  Future<void> submit(WidgetTester tester, String button) async {
    // Typing can enable the button, which shows on the next frame.
    await tester.pump();
    await tester.ensureVisible(find.text(button));
    await tester.pump();
    await tester.tap(find.text(button));
    await tester.pumpAndSettle();
  }

  Future<void> toPhoneScreen(WidgetTester tester) async {
    await submit(tester, 'Continue in English');
    expect(find.text('Enter your mobile number'), findsOneWidget);
  }

  /// From the phone screen.
  Future<void> toCodeScreen(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), '٠١٠١٢٣٤٥٦٧٨');
    await submit(tester, 'Send code');
    expect(find.text('Enter the code'), findsOneWidget);
  }

  testWidgets('signs in, registers and reaches the app', (tester) async {
    final repository = FakeAccountRepository();
    await open(tester, repository);
    expect(find.text('HOME'), findsNothing);

    await toPhoneScreen(tester);
    await toCodeScreen(tester);
    expect(find.textContaining('+20 10 1234 5678'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await submit(tester, 'Continue');

    expect(find.text('Tell us about you'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '  Mona   Ali ');
    await tester.tap(find.byType(Checkbox));
    await submit(tester, 'Start');
    expect(find.text('HOME'), findsOneWidget);
    expect(repository.calls, [
      'requestCode 201012345678',
      'confirmCode 123456',
      'loadAccount',
      'saveAccount rider Mona Ali en',
    ]);
  });

  testWidgets('asks for a valid number, code, name and consent', (
    tester,
  ) async {
    final repository = FakeAccountRepository();
    await open(tester, repository);
    await toPhoneScreen(tester);
    await tester.enterText(find.byType(TextField), '0221234567');
    await submit(tester, 'Send code');
    expect(find.textContaining('Enter an Egyptian mobile'), findsOneWidget);
    expect(repository.calls, isEmpty);

    await toCodeScreen(tester);
    // An incomplete code can't be sent, by the button or the keyboard.
    final calls = repository.calls.length;
    await tester.enterText(find.byType(TextField), '123');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await submit(tester, 'Continue');
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(repository.calls, hasLength(calls));
    await tester.enterText(find.byType(TextField), '000000');
    await submit(tester, 'Continue');
    expect(find.textContaining("isn't right"), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.pump();
    expect(find.textContaining("isn't right"), findsNothing);
    await submit(tester, 'Continue');

    await submit(tester, 'Start');
    expect(find.textContaining('2 to 60'), findsOneWidget);
    expect(find.textContaining('need to agree'), findsOneWidget);
    expect(repository.calls.where((c) => c.startsWith('save')), isEmpty);
  });

  testWidgets('waits a minute before another code', (tester) async {
    final repository = FakeAccountRepository();
    await open(tester, repository);
    await toPhoneScreen(tester);
    await toCodeScreen(tester);
    expect(find.textContaining('new code in'), findsOneWidget);
    expect(find.text('Send a new code'), findsNothing);

    // Going back and continuing with the same number doesn't ask again.
    await submit(tester, 'Change number');
    await submit(tester, 'Send code');
    expect(find.text('Enter the code'), findsOneWidget);
    expect(repository.calls, hasLength(1));

    await tester.pump(const Duration(seconds: 61));
    await submit(tester, 'Send a new code');
    expect(repository.calls, hasLength(2));
    expect(find.textContaining('new code in'), findsOneWidget);
  });

  testWidgets('the system back button returns to the phone number', (
    tester,
  ) async {
    await open(tester, FakeAccountRepository());
    await toPhoneScreen(tester);
    await toCodeScreen(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Enter your mobile number'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Continue in English'), findsOneWidget);
  });

  testWidgets('welcome continues in the chosen language and remembers it', (
    tester,
  ) async {
    await open(tester, FakeAccountRepository());
    await submit(tester, 'المتابعة بالعربية');
    expect(find.text('اكتب رقم موبايلك'), findsOneWidget);
    expect(await loadSavedLocale(), const Locale('ar'));
  });

  testWidgets('each app has its own welcome', (tester) async {
    for (final (app, title) in [
      (AccountApp.rider, 'Your way across Cairo'),
      (AccountApp.driver, 'Welcome behind the wheel'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, FakeAccountRepository(), app: app);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('the code boxes take pasted and Arabic digits', (tester) async {
    final repository = FakeAccountRepository();
    await open(tester, repository);
    await toPhoneScreen(tester);
    await toCodeScreen(tester);
    await tester.enterText(find.byType(TextField), '١٢٣ 456 78');
    await submit(tester, 'Continue');
    expect(repository.calls, contains('confirmCode 123456'));
  });

  testWidgets('a double tap sends one request', (tester) async {
    final repository = FakeAccountRepository()..hold = Completer();
    await open(tester, repository);
    await toPhoneScreen(tester);
    await tester.enterText(find.byType(TextField), '01012345678');
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    await tester.pump();
    expect(repository.calls, hasLength(1));
    repository.hold!.complete();
    repository.hold = null;
    await tester.pumpAndSettle();
    expect(find.text('Enter the code'), findsOneWidget);
  });

  testWidgets('explains failures and allows another try', (tester) async {
    final repository = FakeAccountRepository();
    await open(tester, repository);
    await toPhoneScreen(tester);
    await tester.enterText(find.byType(TextField), '01012345678');
    for (final (failure, message) in [
      (AccountFailure.rateLimited, 'Too many requests'),
      (AccountFailure.deliveryFailed, "couldn't send the code"),
      (AccountFailure.network, 'No connection'),
      (AccountFailure.unknown, 'Something went wrong'),
    ]) {
      repository.nextFailure = failure;
      await submit(tester, 'Send code');
      expect(find.textContaining(message), findsOneWidget);
    }
    await submit(tester, 'Send code');
    expect(find.text('Enter the code'), findsOneWidget);
  });

  testWidgets('opens both documents from the form, and says they are drafts', (
    tester,
  ) async {
    await open(tester, FakeAccountRepository(isSignedIn: true));
    for (final title in ['Terms of use', 'Privacy policy']) {
      await submit(tester, title);
      expect(find.textContaining('test version, not'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Tell us about you'), findsOneWidget);
  });

  testWidgets('a rider opening the driver app joins with the same name', (
    tester,
  ) async {
    final repository = FakeAccountRepository(
      account: testAccount(driver: null),
      isSignedIn: true,
    );
    await open(tester, repository, app: AccountApp.driver);
    expect(find.text('Mona Ali'), findsOneWidget);
    await tester.tap(find.byType(Checkbox));
    await submit(tester, 'Start');
    expect(find.text('HOME'), findsOneWidget);
    expect(repository.calls.last, 'saveAccount driver Mona Ali en');
  });

  testWidgets('changed documents are loaded again before consent', (
    tester,
  ) async {
    final repository = FakeAccountRepository(
      account: testAccount(consentRequired: true),
      isSignedIn: true,
    );
    await open(tester, repository);
    await tester.tap(find.byType(Checkbox));
    repository.nextFailure = AccountFailure.documentsOutdated;
    await submit(tester, 'Start');
    expect(find.textContaining('terms have changed'), findsOneWidget);
    expect(repository.calls.last, 'loadAccount');
    // Earlier consent doesn't carry over to a new version.
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
  });

  testWidgets('a suspended person sees why and can sign out', (tester) async {
    await open(
      tester,
      FakeAccountRepository(
        account: testAccount(rider: AccountStatus.suspended),
        isSignedIn: true,
      ),
    );
    expect(find.text('Your account is suspended'), findsOneWidget);
    expect(find.text('HOME'), findsNothing);
    await submit(tester, 'Sign out');
    expect(find.text('Continue in English'), findsOneWidget);
  });

  testWidgets('a suspended person can copy the support address', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await open(
      tester,
      FakeAccountRepository(
        account: testAccount(rider: AccountStatus.suspended),
        isSignedIn: true,
      ),
    );
    await submit(tester, 'Contact support');
    await submit(tester, 'support@example.com');
    expect(copied, 'support@example.com');
    expect(find.text('Email address copied.'), findsOneWidget);
  });

  testWidgets('a public build never shows the placeholder address', (
    tester,
  ) async {
    await open(
      tester,
      FakeAccountRepository(
        account: testAccount(rider: AccountStatus.suspended),
        isSignedIn: true,
      ),
      environment: AppEnvironment.prod,
    );
    expect(find.text('Your account is suspended'), findsOneWidget);
    expect(find.text('Contact support'), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('returns to sign-in when the session ends', (tester) async {
    final repository = FakeAccountRepository.ready();
    await open(tester, repository);
    expect(find.text('HOME'), findsOneWidget);
    repository.endSession();
    await tester.pumpAndSettle();
    expect(find.text('Continue in English'), findsOneWidget);
  });

  testWidgets('can sign in again after signing out', (tester) async {
    final repository = FakeAccountRepository.ready();
    await open(tester, repository);
    expect(find.text('HOME'), findsOneWidget);
    // Twice, because each sign-in has to work like the first.
    for (var i = 0; i < 2; i++) {
      await repository.signOut();
      await tester.pumpAndSettle();
      await toPhoneScreen(tester);
      await toCodeScreen(tester);
      await tester.enterText(find.byType(TextField), '123456');
      await submit(tester, 'Continue');
      expect(find.text('HOME'), findsOneWidget);
    }
  });

  testWidgets('a sign-out while the account loads wins', (tester) async {
    final repository = FakeAccountRepository.ready()..hold = Completer();
    await open(tester, repository, settle: false);
    repository.endSession();
    await tester.pump();
    repository.hold!.complete();
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsNothing);
    expect(find.text('Continue in English'), findsOneWidget);
  });

  testWidgets('checks the account again when the app comes back', (
    tester,
  ) async {
    final repository = FakeAccountRepository.ready();
    await open(tester, repository);
    Future<void> resume() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    // No network: keep showing the app.
    repository.nextFailure = AccountFailure.network;
    await resume();
    expect(find.text('HOME'), findsOneWidget);

    repository.account = testAccount(rider: AccountStatus.suspended);
    await resume();
    expect(find.text('Your account is suspended'), findsOneWidget);
  });

  testWidgets('a failed start offers a retry', (tester) async {
    final repository = FakeAccountRepository.ready()
      ..nextFailure = AccountFailure.network;
    await open(tester, repository);
    expect(find.text("We couldn't load your account"), findsOneWidget);
    expect(find.textContaining('Check your internet'), findsOneWidget);
    expect(repository.calls, hasLength(1));
    await submit(tester, 'Try again');
    expect(find.text('HOME'), findsOneWidget);
  });

  final screens = <String, FakeAccountRepository Function()>{
    'welcome': FakeAccountRepository.new,
    'phone': FakeAccountRepository.new,
    'code': FakeAccountRepository.new,
    'registration': () => FakeAccountRepository(isSignedIn: true),
    'terms': () => FakeAccountRepository(isSignedIn: true),
    for (final name in ['suspended', 'support'])
      name: () => FakeAccountRepository(
        account: testAccount(rider: AccountStatus.suspended),
        isSignedIn: true,
      ),
    'error': () =>
        FakeAccountRepository.ready()..nextFailure = AccountFailure.unknown,
  };
  for (final MapEntry(key: name, value: create) in screens.entries) {
    for (final language in ['ar', 'en']) {
      for (final brightness in Brightness.values) {
        testWidgets('T-UI-1: $name in $language, ${brightness.name}, '
            'at 200% on a small phone', (tester) async {
          final semantics = tester.ensureSemantics();
          tester.view.physicalSize = const Size(360, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          await open(tester, create(), language: language);
          final arabic = language == 'ar';
          if (name == 'phone' || name == 'code') {
            await submit(
              tester,
              arabic ? 'المتابعة بالعربية' : 'Continue in English',
            );
          }
          if (name == 'code') {
            await tester.enterText(find.byType(TextField), '01012345678');
            await submit(tester, arabic ? 'ابعت الكود' : 'Send code');
          }
          if (name == 'support') {
            await submit(tester, arabic ? 'كلّم الدعم' : 'Contact support');
            await submit(tester, 'support@example.com');
          }
          if (name == 'terms') {
            await submit(tester, arabic ? 'شروط الاستخدام' : 'Terms of use');
          }

          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          expect(
            Directionality.of(
              tester.element(
                name == 'terms'
                    ? find.byType(FourBPage).last
                    : find.byType(AccountScaffold),
              ),
            ),
            arabic ? TextDirection.rtl : TextDirection.ltr,
          );
          semantics.dispose();
        });
      }
    }
  }
}
