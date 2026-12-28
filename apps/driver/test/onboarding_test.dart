// DRV-1 to DRV-4 in the driver app: every setup screen and state, the photos, and
// T-UI-1 for each new screen.
import 'dart:async';

import 'package:driver/app/app.dart';
import 'package:driver/features/onboarding/application/driver_setup_controller.dart';
import 'package:driver/features/onboarding/application/photo_picker.dart';
import 'package:flutter/services.dart';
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

class FakePhotoPicker implements PhotoPicker {
  PhotoFailure? nextFailure;
  bool cancel = false;
  final calls = <String>[];

  @override
  Future<Uint8List?> pick({required bool fromCamera}) async {
    calls.add(fromCamera ? 'camera' : 'gallery');
    final failure = nextFailure;
    nextFailure = null;
    if (failure != null) throw failure;
    return cancel ? null : Uint8List.fromList([calls.length]);
  }

  @override
  Future<void> discardLost() async {}
}

DriverDocument document(
  DocumentKind kind,
  DocumentState state, {
  String? reason,
  DateTime? expiresOn,
  int? daysLeft,
}) => DriverDocument(
  kind: kind,
  state: state,
  rejectReason: reason,
  changedOn: DateTime.utc(2026, 12, 24),
  expiresOn: expiresOn,
  daysLeft: daysLeft,
);

void main() {
  // A tap that hits nothing would let a test pass on the wrong screen.
  WidgetController.hitTestWarningShouldBeFatal = true;

  late FakeAccountRepository account;
  late FakePhotoPicker photos;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    account = FakeAccountRepository.ready();
    photos = FakePhotoPicker();
  });

  Future<void> open(
    WidgetTester tester,
    FakeDriverRepository drivers, {
    String language = 'en',
    bool settle = true,
  }) async {
    tester.platformDispatcher.localesTestValue = [Locale(language)];
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          accountAppProvider.overrideWithValue(AccountApp.driver),
          accountRepositoryProvider.overrideWithValue(account),
          driverRepositoryProvider.overrideWithValue(drivers),
          photoPickerProvider.overrideWithValue(photos),
        ],
        child: const DriverApp(environment: AppEnvironment.dev),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.pump();
    await tester.ensureVisible(find.text(text).last);
    await tester.pump();
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String value) async {
    final field = find.descendant(
      of: find.widgetWithText(FourBTextField, label),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, value);
    await tester.pump();
  }

  /// Opens the photo choice of the box called [box], and takes a photo.
  Future<void> addPhoto(WidgetTester tester, String box) async {
    await tap(tester, box);
    await tap(tester, 'Take a photo');
  }

  bool enabled(WidgetTester tester, String button) =>
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, button))
          .onPressed !=
      null;

  testWidgets('a new driver fills in everything and sends it', (tester) async {
    final drivers = FakeDriverRepository.started();
    await open(tester, drivers);
    expect(find.text('Three steps to your first trip'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tap(tester, 'Continue');

    // D06. Nothing is sent before it is complete.
    await tap(tester, 'Save and continue');
    expect(
      find.text('Enter your full name, with at least two names.'),
      findsOneWidget,
    );
    expect(find.text('Choose a date.'), findsOneWidget);
    expect(find.text('Choose the area you live in.'), findsOneWidget);
    expect(drivers.calls, ['loadSetup']);
    await type(tester, 'Full name, as on your ID', ' Karim  Mostafa Ali ');
    await tap(tester, 'Choose a date');
    await tap(tester, 'OK');
    await tap(tester, 'Choose your area');
    await tap(tester, 'Maadi');
    await tap(tester, 'Save and continue');
    expect(drivers.sentDetails!.fullName, 'Karim Mostafa Ali');
    expect(drivers.sentDetails!.dateOfBirth, DateTime.utc(2005, 12, 26));
    expect(drivers.sentDetails!.area, DriverArea.maadi);

    // D07
    expect(find.text('Your vehicle'), findsOneWidget);
    await tap(tester, 'Save and continue');
    expect(find.text('Enter the make and the model.'), findsOneWidget);
    expect(find.text('Enter a year from 1990 to 2027.'), findsOneWidget);
    expect(find.text('Enter the colour.'), findsOneWidget);
    expect(find.textContaining('Enter the plate in Arabic'), findsOneWidget);
    await tap(tester, 'Comfort car');
    await type(tester, 'Make and model', 'Toyota Corolla');
    await type(tester, 'Year', '٢٠١٩');
    await type(tester, 'Colour', 'White');
    await type(tester, 'Plate', 'سنق٤٨٢٦');
    await tap(tester, 'Save and continue');
    final vehicle = drivers.sentVehicle!;
    expect(vehicle.type, VehicleType.comfort);
    expect(vehicle.year, 2019);
    expect(vehicle.plate, 'س ن ق 4826');

    // D08, D09 and D46
    expect(find.text('Your documents'), findsOneWidget);
    expect(find.text('Add photo'), findsNWidgets(5));
    expect(enabled(tester, 'Send for review'), isFalse);

    for (final name in ['National ID', 'Driving licence', 'Vehicle licence']) {
      await tap(tester, name);
      expect(enabled(tester, 'Save document'), isFalse);
      await addPhoto(tester, 'Front side');
      expect(find.text('Front side added'), findsOneWidget);
      expect(enabled(tester, 'Save document'), isFalse);
      await addPhoto(tester, 'Back side');
      expect(enabled(tester, 'Save document'), isFalse);
      await tap(tester, 'Choose a date');
      await tap(tester, 'OK');
      await tap(tester, 'Save document');
    }
    expect(find.text('Added'), findsNWidgets(3));
    await tap(tester, 'Criminal record');
    expect(find.text('It must be less than 3 months old.'), findsOneWidget);
    await addPhoto(tester, 'Photo of the certificate');
    await tap(tester, 'Choose a date');
    await tap(tester, 'OK');
    await tap(tester, 'Save document');
    await tap(tester, 'Your photo');
    expect(find.text('Choose a date'), findsNothing);
    await tap(tester, 'Take a photo or choose one');
    await tap(tester, 'Choose from your phone');
    await tap(tester, 'Save document');
    expect(photos.calls.last, 'gallery');
    expect(drivers.calls.where((call) => call.startsWith('saveDocument')), [
      startsWith('saveDocument national_id file-'),
      startsWith('saveDocument driving_licence file-'),
      startsWith('saveDocument vehicle_licence file-'),
      allOf(startsWith('saveDocument criminal_record'), contains(' null ')),
      allOf(startsWith('saveDocument photo'), endsWith('null null')),
    ]);

    await tap(tester, 'Send for review');
    expect(drivers.calls.last, 'submit');
    expect(find.text("We're checking your documents"), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('stops and comes back, and corrects a finished step', (
    tester,
  ) async {
    final drivers = FakeDriverRepository(
      testSetup(
        status: DriverStatus.draft,
        vehicle: false,
        state: DocumentState.missing,
        reviewNote: 'Use the name on your ID.',
      ),
    );
    await open(tester, drivers);
    expect(
      find.text('We sent your application back: Use the name on your ID.'),
      findsOneWidget,
    );
    expect(find.text('Done'), findsOneWidget);
    await tap(tester, 'Finish later');
    expect(find.text('Sign out'), findsOneWidget);
    // Nothing to show there yet.
    expect(find.text('Vehicle'), findsNothing);
    await tap(tester, 'Home');

    await tap(tester, 'Your details');
    expect(find.text('Karim Mostafa Ali'), findsOneWidget);
    expect(find.text('14 March 1994'), findsOneWidget);
    expect(find.text('Maadi'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Three steps to your first trip'), findsOneWidget);
  });

  testWidgets('shows a rejected document, and sends a new one', (tester) async {
    final drivers = FakeDriverRepository(
      testSetup(
        status: DriverStatus.submitted,
        vehicleStatus: ReviewStatus.pending,
        documents: {
          DocumentKind.vehicleLicence: document(
            DocumentKind.vehicleLicence,
            DocumentState.rejected,
            reason: 'The photo is blurry.',
          ),
          DocumentKind.photo: document(
            DocumentKind.photo,
            DocumentState.pending,
          ),
        },
      ),
    );
    await open(tester, drivers);
    expect(find.text('A document needs your attention'), findsOneWidget);
    await tap(tester, 'See my documents');
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('The photo is blurry.'), findsOneWidget);
    expect(find.text('In review'), findsOneWidget);
    expect(find.text('Sent 24 December 2026'), findsOneWidget);
    expect(find.text('Checked today'), findsNWidgets(3));

    await tap(tester, 'Vehicle licence');
    expect(find.text('Rejected: The photo is blurry.'), findsOneWidget);
    await addPhoto(tester, 'Front side');
    await addPhoto(tester, 'Back side');
    await tap(tester, 'Choose a date');
    await tap(tester, 'OK');
    await tap(tester, 'Send again');
    expect(find.text('In review'), findsNWidgets(2));
    expect(find.text('Rejected'), findsNothing);
  });

  testWidgets('a lost connection keeps the photos and sends them once', (
    tester,
  ) async {
    final drivers = FakeDriverRepository.started();
    await open(tester, drivers);
    // The documents step is open before the others in this test only.
    drivers.setup = testSetup(
      status: DriverStatus.draft,
      state: DocumentState.missing,
    );
    await open(tester, drivers);
    await tap(tester, 'Continue');
    await tap(tester, 'Your photo');
    await addPhoto(tester, 'Face and shoulders');
    drivers.calls.clear();
    drivers.nextFailure = DriverFailure.network;
    await tap(tester, 'Save document');
    expect(
      find.text('No connection. Check your internet and try again.'),
      findsOneWidget,
    );
    expect(find.text('Photo added'), findsOneWidget);

    // Uploaded, but the answer to saving gets lost.
    drivers.hold = Completer();
    await tester.tap(find.text('Save document'));
    await tester.pump();
    expect(find.text('Sending…'), findsOneWidget);
    // Leaving now would lose the photo.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Sending…'), findsOneWidget);
    final hold = drivers.hold!;
    drivers.hold = null;
    hold.complete();
    drivers.nextFailure = null;
    await tester.pumpAndSettle();
    expect(drivers.calls, [
      'uploadPhoto photo',
      'uploadPhoto photo',
      'saveDocument photo file-2 null null',
    ]);
  });

  testWidgets('a retry after a failed save uses the uploaded photo', (
    tester,
  ) async {
    final drivers = _FailingSave(
      testSetup(status: DriverStatus.draft, state: DocumentState.missing),
    );
    await open(tester, drivers);
    await tap(tester, 'Continue');
    await tap(tester, 'Your photo');
    await addPhoto(tester, 'Face and shoulders');
    await tap(tester, 'Save document');
    await tap(tester, 'Save document');
    expect(
      drivers.calls.where((call) => call.startsWith('uploadPhoto')),
      hasLength(1),
    );
    expect(find.text('Added'), findsOneWidget);
  });

  testWidgets('explains a photo problem, and allows a cancel', (tester) async {
    await open(
      tester,
      FakeDriverRepository(
        testSetup(status: DriverStatus.draft, state: DocumentState.missing),
      ),
    );
    await tap(tester, 'Continue');
    await tap(tester, 'Your photo');
    photos.nextFailure = PhotoFailure.camera;
    await addPhoto(tester, 'Face and shoulders');
    expect(find.textContaining("couldn't open the camera"), findsOneWidget);
    photos.nextFailure = PhotoFailure.unreadable;
    await addPhoto(tester, 'Face and shoulders');
    expect(find.textContaining("couldn't open that photo"), findsOneWidget);
    photos.cancel = true;
    await addPhoto(tester, 'Face and shoulders');
    expect(find.text('Photo added'), findsNothing);
    expect(enabled(tester, 'Save document'), isFalse);
  });

  testWidgets('congratulates an approved driver once', (tester) async {
    final drivers = FakeDriverRepository(testSetup(approvedAt: 'monday'));
    await open(tester, drivers);
    expect(find.text("You're approved, Karim"), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tap(tester, 'Continue');
    expect(find.text('Hi Mona Ali'), findsOneWidget);

    await open(tester, drivers);
    expect(find.text('Hi Mona Ali'), findsOneWidget);
    // Another approval is news again.
    drivers.setup = testSetup(approvedAt: 'friday');
    await open(tester, drivers);
    expect(find.text("You're approved, Karim"), findsOneWidget);
  });

  testWidgets('a rejected applicant sees why, and can only read', (
    tester,
  ) async {
    await open(
      tester,
      FakeDriverRepository(
        testSetup(
          status: DriverStatus.rejected,
          reviewNote: "Your details don't match your documents.",
        ),
      ),
    );
    expect(
      find.text(
        "Your details don't match your documents.\n"
        'Contact support if you think this is a mistake.',
      ),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);
    await tap(tester, 'Contact support');
    expect(find.text('support@example.com'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tap(tester, 'See my documents');
    expect(find.byType(FilledButton), findsNothing);
    await tap(tester, 'National ID');
    expect(find.text('Front side'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tap(tester, 'Sign out');
    expect(find.text('Continue in English'), findsOneWidget);
  });

  testWidgets('warns before and after a document expires', (tester) async {
    FakeDriverRepository licence(DocumentState state, DateTime day, int left) =>
        FakeDriverRepository(
          testSetup(
            documents: {
              DocumentKind.drivingLicence: document(
                DocumentKind.drivingLicence,
                state,
                expiresOn: day,
                daysLeft: left,
              ),
            },
          ),
        );
    await open(
      tester,
      licence(DocumentState.expiring, DateTime.utc(2027, 1, 7), 12),
    );
    expect(find.text('Hi Mona Ali'), findsOneWidget);
    await tap(tester, 'Account');
    expect(find.text('White Toyota Corolla'), findsOneWidget);
    expect(find.text('Driving licence ends in 12 days'), findsOneWidget);
    await tap(tester, 'Documents');
    expect(
      find.text(
        'Replace your driving licence before 7 January 2027 to stay online.',
      ),
      findsOneWidget,
    );
    expect(find.text('Ends 7 January 2027'), findsOneWidget);
    expect(find.text('Until 30 November 2027'), findsNWidgets(3));
    await tap(tester, 'Replace driving licence');
    expect(find.text('Front side'), findsOneWidget);

    await open(
      tester,
      licence(DocumentState.expired, DateTime.utc(2026, 12, 25), -1),
    );
    expect(find.text('A document needs your attention'), findsOneWidget);
    await tap(tester, 'See my documents');
    expect(
      find.textContaining('Your driving licence has expired.'),
      findsOneWidget,
    );
    expect(find.text('Ended 25 December 2026'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
  });

  testWidgets('says when an expired document waits for its replacement', (
    tester,
  ) async {
    await open(
      tester,
      FakeDriverRepository(
        testSetup(
          documentsInForce: false,
          documents: {
            DocumentKind.drivingLicence: document(
              DocumentKind.drivingLicence,
              DocumentState.pending,
            ),
          },
        ),
      ),
    );
    expect(find.text("We're checking your documents"), findsOneWidget);
    expect(
      find.text("You can't go online until they're approved."),
      findsOneWidget,
    );
    await tap(tester, 'See my documents');
    expect(find.text('Until 30 November 2027'), findsNWidgets(3));
  });

  testWidgets('a corrected date after a failed save sends the photo again', (
    tester,
  ) async {
    final drivers = _FailingSave(
      testSetup(status: DriverStatus.draft, state: DocumentState.missing),
    );
    await open(tester, drivers);
    await tap(tester, 'Continue');
    await tap(tester, 'Criminal record');
    await addPhoto(tester, 'Photo of the certificate');
    await tap(tester, 'Choose a date');
    await tap(tester, 'OK');
    await tap(tester, 'Save document');
    // The server may have saved the first date with that photo.
    await tap(tester, '26 December 2026');
    await tap(tester, '20');
    await tap(tester, 'OK');
    await tap(tester, 'Save document');
    expect(
      drivers.calls.where((call) => call.startsWith('uploadPhoto')),
      hasLength(2),
    );
    expect(drivers.calls.last, endsWith('2026-12-20'));
  });

  testWidgets('sends a changed vehicle for review', (tester) async {
    final drivers = FakeDriverRepository();
    await open(tester, drivers);
    await tap(tester, 'Account');
    await tap(tester, 'Vehicle');
    expect(find.text('Edit your vehicle'), findsOneWidget);
    expect(find.textContaining('Our team reviews changes.'), findsOneWidget);
    // Sending the same vehicle again would do nothing.
    expect(enabled(tester, 'Send for review'), isFalse);
    await type(tester, 'Colour', 'Red');
    await tap(tester, 'Send for review');
    expect(drivers.sentVehicle!.colour, 'Red');
    expect(find.text('Red Toyota Corolla'), findsOneWidget);
    await tap(tester, 'Home');
    expect(find.text("We're checking your vehicle"), findsOneWidget);

    drivers.setup = testSetup(
      vehicleStatus: ReviewStatus.rejected,
      vehicleRejectReason: 'The plate is wrong.',
    );
    await open(tester, drivers);
    expect(find.text("We couldn't approve your vehicle"), findsOneWidget);
    expect(find.text('The plate is wrong.'), findsOneWidget);
    await tap(tester, 'Edit your vehicle');
    expect(find.text('Rejected: The plate is wrong.'), findsOneWidget);
    // The same details may be right after all, so they can be sent again.
    expect(enabled(tester, 'Send for review'), isTrue);
  });

  testWidgets('shows what changed on the server after coming back', (
    tester,
  ) async {
    final drivers = FakeDriverRepository(
      testSetup(
        status: DriverStatus.submitted,
        state: DocumentState.pending,
        vehicleStatus: ReviewStatus.pending,
      ),
    );
    await open(tester, drivers);
    expect(find.text("We're checking your documents"), findsOneWidget);
    drivers.setup = testSetup(approvedAt: 'today');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text("You're approved, Karim"), findsOneWidget);
  });

  testWidgets('explains a failed load, and tries again', (tester) async {
    final drivers = FakeDriverRepository()..nextFailure = DriverFailure.network;
    await open(tester, drivers);
    expect(find.text("We couldn't load your application"), findsOneWidget);
    await tap(tester, 'Try again');
    expect(find.text('Hi Mona Ali'), findsOneWidget);
  });

  testWidgets('a suspension found while saving closes the app screens', (
    tester,
  ) async {
    final drivers = FakeDriverRepository();
    await open(tester, drivers);
    await tap(tester, 'Account');
    await tap(tester, 'Vehicle');
    await type(tester, 'Colour', 'Red');
    account.account = testAccount(driver: AccountStatus.suspended);
    drivers.nextFailure = DriverFailure.suspended;
    await tap(tester, 'Send for review');
    expect(find.text('Your account is suspended'), findsOneWidget);
  });

  testWidgets('the next driver never sees the last one', (tester) async {
    final drivers = FakeDriverRepository();
    await open(tester, drivers);
    await tap(tester, 'Account');
    expect(find.text('White Toyota Corolla'), findsOneWidget);
    await tap(tester, 'Sign out');
    drivers.setup = FakeDriverRepository.started().setup;
    await tap(tester, 'Continue in English');
    await tester.enterText(find.byType(TextField), '01012345678');
    await tap(tester, 'Send code');
    await tester.enterText(find.byType(TextField), '123456');
    await tap(tester, 'Continue');
    expect(find.text('Three steps to your first trip'), findsOneWidget);
  });

  testWidgets('blocks screenshots on document screens only', (tester) async {
    final secure = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('fourb/secure_screen'),
      (call) async {
        secure.add(call.arguments);
        return null;
      },
    );
    await open(tester, FakeDriverRepository());
    await tap(tester, 'Account');
    expect(secure, isEmpty);
    await tap(tester, 'Documents');
    await tap(tester, 'National ID');
    expect(secure, [true]);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
    expect(secure, [true, false]);
  });

  testWidgets('the Arabic form and calendar use the digits 0-9', (
    tester,
  ) async {
    await open(
      tester,
      FakeDriverRepository(
        testSetup(status: DriverStatus.draft, vehicle: false),
      ),
      language: 'ar',
    );
    await tap(tester, 'بياناتك');
    await tap(tester, '14 مارس 1994');
    expect(find.text('1994'), findsOneWidget);
    expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
    await tap(tester, '1995');
    expect(find.text('14'), findsOneWidget);
    expect(find.textContaining(RegExp('[٠-٩]')), findsNothing);
  });

  final allStates = testSetup(
    documents: {
      DocumentKind.nationalId: document(
        DocumentKind.nationalId,
        DocumentState.expired,
        expiresOn: DateTime.utc(2026, 12, 25),
        daysLeft: -1,
      ),
      DocumentKind.drivingLicence: document(
        DocumentKind.drivingLicence,
        DocumentState.expiring,
        expiresOn: DateTime.utc(2027, 1, 7),
        daysLeft: 12,
      ),
      DocumentKind.vehicleLicence: document(
        DocumentKind.vehicleLicence,
        DocumentState.rejected,
        reason: 'The photo is blurry and the date is hard to read.',
      ),
      DocumentKind.criminalRecord: document(
        DocumentKind.criminalRecord,
        DocumentState.pending,
      ),
    },
  );
  final draft = testSetup(
    status: DriverStatus.draft,
    vehicle: false,
    state: DocumentState.missing,
    reviewNote: 'Use the name on your ID.',
  );

  // Each path is what to tap, by the English and the Arabic text.
  final screens = <(String, DriverSetup, List<(String, String)>)>[
    ('D05', draft, []),
    ('D06', draft, [('Your details', 'بياناتك')]),
    ('D06 areas', draft, [('Your details', 'بياناتك'), ('Maadi', 'المعادي')]),
    ('D07', draft, [('Continue', 'كمّل')]),
    (
      'D07 errors',
      draft,
      [('Continue', 'كمّل'), ('Save and continue', 'حفظ ومتابعة')],
    ),
    (
      'D08',
      testSetup(status: DriverStatus.draft, state: DocumentState.missing),
      [('Continue', 'كمّل')],
    ),
    (
      'D09',
      testSetup(status: DriverStatus.draft, state: DocumentState.missing),
      [('Continue', 'كمّل'), ('Driving licence', 'رخصة القيادة')],
    ),
    (
      'D46',
      testSetup(status: DriverStatus.draft, state: DocumentState.missing),
      [('Continue', 'كمّل'), ('Criminal record', 'الفيش الجنائي')],
    ),
    (
      'photo choice',
      testSetup(status: DriverStatus.draft, state: DocumentState.missing),
      [
        ('Continue', 'كمّل'),
        ('Criminal record', 'الفيش الجنائي'),
        ('Photo of the certificate', 'صورة الشهادة'),
      ],
    ),
    (
      'D10',
      allStates,
      [('See my documents', 'شوف أوراقي'), ('Vehicle licence', 'رخصة العربية')],
    ),
    (
      'D11',
      testSetup(status: DriverStatus.submitted, state: DocumentState.pending),
      [],
    ),
    ('D12', testSetup(approvedAt: 'monday'), []),
    ('D41', allStates, [('Account', 'حسابي')]),
    ('D42', allStates, [('See my documents', 'شوف أوراقي')]),
    ('D47', testSetup(), [('Account', 'حسابي'), ('Vehicle', 'العربية')]),
    (
      'D48',
      testSetup(
        status: DriverStatus.rejected,
        reviewNote: "Your details don't match your documents.",
      ),
      [],
    ),
    ('vehicle in review', testSetup(vehicleStatus: ReviewStatus.pending), []),
  ];
  for (final language in ['ar', 'en']) {
    for (final brightness in Brightness.values) {
      testWidgets('every setup screen is accessible in $language, '
          '${brightness.name}, at 200% text on a small phone', (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        for (final (name, setup, path) in screens) {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          SharedPreferencesAsyncPlatform.instance =
              InMemorySharedPreferencesAsync.empty();
          await open(tester, FakeDriverRepository(setup), language: language);
          for (final (english, arabic) in path) {
            await tap(tester, language == 'ar' ? arabic : english);
          }
          expect(tester.takeException(), isNull, reason: name);
          for (final guideline in [
            androidTapTargetGuideline,
            labeledTapTargetGuideline,
            textContrastGuideline,
          ]) {
            await expectLater(tester, meetsGuideline(guideline), reason: name);
          }
          expect(
            Directionality.of(tester.element(find.byType(Text).last)),
            language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          );
        }
        semantics.dispose();
      });
    }
  }
}

/// The photo arrives, but saving fails the first time.
class _FailingSave extends FakeDriverRepository {
  _FailingSave(super.setup);

  var _failed = false;

  @override
  Future<DriverSetup> saveDocument({
    required DocumentKind kind,
    required String frontPath,
    String? backPath,
    DateTime? date,
  }) {
    if (!_failed) {
      _failed = true;
      throw DriverFailure.network;
    }
    return super.saveDocument(
      kind: kind,
      frontPath: frontPath,
      backPath: backPath,
      date: date,
    );
  }
}
