// Phase 3 in the rider app: location, search, the pin, prices and saved places.
import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_testing/fourb_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support/rider.dart';

const home = 'Where are you going, Mona?';
const permission = 'Find your pickup point';

FakeDeviceLocation atMaadi() =>
    FakeDeviceLocation(access: LocationAccess.granted, position: maadi);

SavedPlace saved(SavedPlaceKind kind, {String? name, Place place = road9}) =>
    SavedPlace(id: kind.name, kind: kind, name: name, place: place);

Finder field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(FourBTextField));

String typed(WidgetTester tester, String label) => tester
    .widget<TextField>(
      find.descendant(of: field(label), matching: find.byType(TextField)),
    )
    .controller!
    .text;

Future<void> type(WidgetTester tester, String label, String text) async {
  await tester.enterText(
    find.descendant(of: field(label), matching: find.byType(TextField)),
    text,
  );
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
}

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('location', () {
    testWidgets('explains before it asks, and only asks on a tap', (
      tester,
    ) async {
      final location = FakeDeviceLocation(
        afterRequest: LocationAccess.granted,
        position: maadi,
      );
      await openRider(tester, location: location);
      expect(find.text(permission), findsOneWidget);
      expect(find.text('Account'), findsNothing);
      expect(location.calls, isEmpty);

      await tapText(tester, 'Allow location');
      expect(location.calls, ['request', 'current']);
      expect(find.text(home), findsOneWidget);
      expect(topMap(tester).scene.position, maadi.point);
      expect(topMap(tester).scene.focus, [maadi.point]);
    });

    testWidgets('a rider without GPS types the pickup, and sees prices', (
      tester,
    ) async {
      final location = FakeDeviceLocation();
      final rides = FakeRideRepository();
      await openRider(tester, location: location, rides: rides);
      await tapText(tester, 'Enter pickup myself');
      expect(find.text('Plan your ride'), findsOneWidget);
      expect(location.calls, isEmpty);

      await type(tester, 'Pickup', 'road');
      await tapText(tester, '12 Road 9');
      expect(find.text('Is this your pickup point?'), findsOneWidget);
      await tapText(tester, 'Set pickup');
      expect(typed(tester, 'Pickup'), '12 Road 9, Maadi, Cairo');

      await type(tester, 'Destination', 'tahrir');
      await tapText(tester, 'Tahrir Square');
      expect(find.text('Is this the right place?'), findsOneWidget);
      await tapText(tester, 'Set destination');

      expect(find.text('Choose a ride'), findsOneWidget);
      expect(find.text('EGP 85'), findsOneWidget);
      expect(find.text('EGP 120'), findsOneWidget);
      expect(find.text('EGP 45'), findsOneWidget);
      final scene = topMap(tester).scene;
      expect(scene.pickup, road9.point);
      expect(scene.destination, tahrir.point);
      expect(scene.route, hasLength(3));
      expect(location.calls, isEmpty);
    });

    testWidgets('does not ask again after a no', (tester) async {
      await openRider(tester);
      await tapText(tester, 'Allow location');
      expect(find.text(home), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await openRider(tester);
      expect(find.text(home), findsOneWidget);
    });

    for (final (access, title, settings) in [
      (LocationAccess.serviceOff, 'Location is off', true),
      (LocationAccess.blocked, "4B can't use your location", true),
      (LocationAccess.granted, "We couldn't find you", false),
    ]) {
      testWidgets('says why there is no position: ${access.name}', (
        tester,
      ) async {
        final location = FakeDeviceLocation(access: access);
        await openRider(tester, location: location);
        await tester.tap(find.byTooltip('Show my location'));
        await tester.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        if (settings) {
          await tapText(tester, 'Open settings');
          expect(location.calls.last, 'openSettings ${access.name}');
        } else {
          expect(find.text('Open settings'), findsNothing);
          location.position = maadi;
          await tapText(tester, 'Try again');
          expect(topMap(tester).scene.position, maadi.point);
        }
        expect(find.text(title), findsNothing);
      });
    }

    testWidgets('looks again when the app comes back from the settings', (
      tester,
    ) async {
      final location = FakeDeviceLocation(access: LocationAccess.serviceOff);
      await openRider(tester, location: location);
      expect(topMap(tester).scene.position, isNull);
      location
        ..access = LocationAccess.granted
        ..position = maadi;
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
      expect(topMap(tester).scene.position, maadi.point);
      expect(location.calls, isNot(contains('request')));
    });

    testWidgets('an approximate position is shown, but is no pickup', (
      tester,
    ) async {
      final rides = FakeRideRepository();
      await openRider(
        tester,
        rides: rides,
        location: FakeDeviceLocation(
          access: LocationAccess.granted,
          position: DevicePosition(maadi.point, accuracyM: 2000),
        ),
      );
      expect(topMap(tester).scene.position, maadi.point);
      await tapText(tester, 'Search for a place or address');
      expect(typed(tester, 'Pickup'), isEmpty);
      expect(rides.calls, isNot(contains('describe en')));
    });
  });

  group('planning', () {
    testWidgets('fills in the pickup from the phone', (tester) async {
      await openRider(tester, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      expect(typed(tester, 'Pickup'), '12 Road 9, Maadi, Cairo');
      await type(tester, 'Destination', 'tahrir');
      await tapText(tester, 'Tahrir Square');
      await tapText(tester, 'Set destination');
      expect(find.text('Choose a ride'), findsOneWidget);
    });

    testWidgets('uses the position even when its address is unknown', (
      tester,
    ) async {
      final rides = FakeRideRepository();
      await openRider(tester, location: atMaadi(), rides: rides);
      rides.nextFailure = RideFailure.unavailable;
      await tapText(tester, 'Search for a place or address');
      expect(typed(tester, 'Pickup'), 'Pin on the map');
    });

    testWidgets('waits for a pause in typing, and asks once for each text', (
      tester,
    ) async {
      final rides = FakeRideRepository();
      await openRider(tester, rides: rides, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      final destination = find.descendant(
        of: field('Destination'),
        matching: find.byType(TextField),
      );
      Iterable<String> searches() =>
          rides.calls.where((call) => call.startsWith('search'));

      await tester.enterText(destination, 'ta');
      await tester.pump(const Duration(seconds: 1));
      expect(searches(), isEmpty);
      for (final text in ['tah', 'tahr', 'tahri']) {
        await tester.enterText(destination, text);
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(searches(), isEmpty);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(searches(), ['search tahri en']);

      await type(tester, 'Destination', 'road');
      await type(tester, 'Destination', 'tahri');
      expect(searches(), ['search tahri en', 'search road en']);
      expect(find.text('Tahrir Square'), findsOneWidget);
    });

    testWidgets('a slow answer never replaces a newer one', (tester) async {
      final rides = FakeRideRepository();
      await openRider(tester, rides: rides, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      final slow = rides.hold = Completer<void>();
      await tester.enterText(
        find.descendant(
          of: field('Destination'),
          matching: find.byType(TextField),
        ),
        'road',
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Searching…'), findsOneWidget);
      rides.hold = null;
      await type(tester, 'Destination', 'tahrir');
      slow.complete();
      await tester.pumpAndSettle();
      expect(find.text('Tahrir Square'), findsOneWidget);
      expect(find.text('Maadi, Cairo'), findsNothing);
    });

    testWidgets('says when nothing was found or the search failed', (
      tester,
    ) async {
      final rides = FakeRideRepository();
      await openRider(tester, rides: rides, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      await type(tester, 'Destination', 'nowhere');
      expect(find.textContaining('Nothing found'), findsOneWidget);
      rides.nextFailure = RideFailure.network;
      await type(tester, 'Destination', 'tahrir');
      expect(find.textContaining('No connection'), findsOneWidget);
    });

    testWidgets('half a search never stays in the field', (tester) async {
      await openRider(tester, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      await type(tester, 'Pickup', 'tah');
      await type(tester, 'Destination', 'x');
      expect(typed(tester, 'Pickup'), '12 Road 9, Maadi, Cairo');
    });

    testWidgets('picks a point by moving the map under the pin', (
      tester,
    ) async {
      final rides = FakeRideRepository();
      await openRider(tester, rides: rides, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      await tapText(tester, 'Pick on the map');
      expect(topMap(tester).scene.focus, [maadi.point]);

      rides.described = tahrir;
      final slow = rides.hold = Completer<void>();
      topMap(tester).onMoved!(const GeoPoint(30.05, 31.24));
      await tester.pump();
      expect(find.text('Finding the address…'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Set destination'),
            )
            .enabled,
        isFalse,
      );
      rides.hold = null;
      slow.complete();
      await tester.pumpAndSettle();
      expect(find.text('Tahrir Square'), findsOneWidget);
      await tapText(tester, 'Set destination');
      expect(topMap(tester).scene.destination, const GeoPoint(30.05, 31.24));
    });

    testWidgets('a pin works without an address', (tester) async {
      final rides = FakeRideRepository();
      await openRider(tester, rides: rides, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      rides.nextFailure = RideFailure.unavailable;
      await tapText(tester, 'Pick on the map');
      expect(find.text('Pin on the map'), findsOneWidget);
      expect(find.textContaining("couldn't find the address"), findsOneWidget);
      await tapText(tester, 'Set destination');
      expect(find.text('Choose a ride'), findsOneWidget);
    });

    testWidgets('an old position is no pickup, even when no new one comes', (
      tester,
    ) async {
      var now = DateTime(2026, 12, 27, 12);
      await withClock(Clock(() => now), () async {
        final location = atMaadi();
        await openRider(tester, location: location);
        now = now.add(const Duration(minutes: 30));
        location.position = null;
        await tapText(tester, 'Search for a place or address');
        expect(typed(tester, 'Pickup'), isEmpty);
      });
    });

    testWidgets('"Use my location" fills in the pickup once', (tester) async {
      final location = atMaadi();
      final rides = FakeRideRepository();
      await openRider(tester, location: location, rides: rides);
      await tapText(tester, 'Search for a place or address');
      await type(tester, 'Pickup', 'tahrir');
      await tapText(tester, 'Tahrir Square');
      await tapText(tester, 'Set pickup');
      expect(typed(tester, 'Pickup'), 'Tahrir Square, Downtown, Cairo');

      await tester.tap(field('Pickup'));
      await tester.pumpAndSettle();
      final slow = rides.hold = Completer<void>();
      await tester.tap(find.text('Use my location'));
      await tester.pump();
      expect(find.text('Use my location'), findsNothing);
      rides.hold = null;
      slow.complete();
      await tester.pumpAndSettle();
      expect(typed(tester, 'Pickup'), '12 Road 9, Maadi, Cairo');
      expect(find.text('Use my location'), findsNothing);
    });

    testWidgets('a late position never replaces what the rider chose', (
      tester,
    ) async {
      final location = FakeDeviceLocation(access: LocationAccess.granted);
      await openRider(tester, location: location);
      await tapText(tester, 'Search for a place or address');
      final slow = location.hold = Completer<void>();
      await tester.tap(find.text('Use my location'));
      await tester.pump();
      await type(tester, 'Pickup', 'tahrir');
      await tapText(tester, 'Tahrir Square');
      location
        ..position = maadi
        ..hold = null;
      slow.complete();
      await tester.pumpAndSettle();
      expect(find.text('Is this your pickup point?'), findsOneWidget);
      await tapText(tester, 'Set pickup');
      expect(typed(tester, 'Pickup'), 'Tahrir Square, Downtown, Cairo');
    });

    testWidgets('going back from the map leaves no old results', (
      tester,
    ) async {
      await openRider(tester, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      await type(tester, 'Destination', 'tahrir');
      await tapText(tester, 'Tahrir Square');
      await tapText(tester, 'Search instead');
      expect(typed(tester, 'Destination'), isEmpty);
      expect(find.text('Tahrir Square'), findsNothing);
    });

    testWidgets('refuses a destination outside the area', (tester) async {
      await openRider(tester, location: atMaadi());
      await tapText(tester, 'Search for a place or address');
      await type(tester, 'Destination', 'sokhna');
      await tapText(tester, 'Ain Sokhna');
      expect(find.text("We don't go there yet"), findsOneWidget);
      expect(find.text('Outside our Cairo service area'), findsOneWidget);
      expect(find.text('Set destination'), findsNothing);
      await tapText(tester, 'Choose another place');
      expect(find.text('Plan your ride'), findsOneWidget);
      expect(find.text('See prices'), findsNothing);
    });

    testWidgets('a saved place is checked on the map, then priced', (
      tester,
    ) async {
      await openRider(
        tester,
        location: atMaadi(),
        rides: FakeRideRepository(
          saved: [
            saved(SavedPlaceKind.home),
            saved(SavedPlaceKind.work, place: tahrir),
          ],
        ),
      );
      await tapText(tester, 'Work');
      expect(find.text('Is this the right place?'), findsOneWidget);
      await tapText(tester, 'Set destination');
      expect(find.text('Choose a ride'), findsOneWidget);
      expect(topMap(tester).scene.destination, tahrir.point);
    });
  });

  group('prices', () {
    Future<FakeRideRepository> prices(
      WidgetTester tester, {
      RideFailure? failure,
      Locale locale = const Locale('en'),
    }) async {
      final rides = FakeRideRepository(
        saved: [saved(SavedPlaceKind.work, place: tahrir)],
      );
      await openRider(
        tester,
        device: [locale],
        location: atMaadi(),
        rides: rides,
      );
      final arabic = locale.languageCode == 'ar';
      await tapText(tester, arabic ? 'الشغل' : 'Work');
      rides.nextFailure = failure;
      await tapText(tester, arabic ? 'حدد الوجهة' : 'Set destination');
      return rides;
    }

    testWidgets('selects one ride at a time, and cannot book yet', (
      tester,
    ) async {
      await prices(tester);
      VehicleOption option(String title) => tester.widget<VehicleOption>(
        find.ancestor(
          of: find.text(title),
          matching: find.byType(VehicleOption),
        ),
      );
      expect(option('Economy').selected, isTrue);
      await tapText(tester, 'Motorbike');
      expect(option('Motorbike').selected, isTrue);
      expect(option('Economy').selected, isFalse);
      expect(option('Motorbike').subtitle, '1 seat');
      expect(find.textContaining('test prices'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);
    });

    testWidgets('reads right in Arabic', (tester) async {
      await prices(tester, locale: const Locale('ar'));
      expect(find.text('اختار رحلتك'), findsOneWidget);
      expect(find.text('85 جنيه'), findsOneWidget);
      expect(find.text('4 كراسي'), findsNWidgets(2));
      expect(find.text('كرسي واحد'), findsOneWidget);
    });

    testWidgets('stop holding after 5 minutes', (tester) async {
      final rides = await prices(tester);
      await tester.pump(const Duration(minutes: 4, seconds: 50));
      expect(find.text('EGP 85'), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.text('EGP 85'), findsNothing);
      expect(find.textContaining('held for 5 minutes'), findsOneWidget);
      await tapText(tester, 'Get new prices');
      expect(find.text('EGP 85'), findsOneWidget);
      expect(rides.calls.where((call) => call == 'quote'), hasLength(2));
    });

    testWidgets('say why new ones did not come', (tester) async {
      final rides = await prices(tester);
      await tester.pump(const Duration(minutes: 5, seconds: 1));
      await tester.pumpAndSettle();
      rides.nextFailure = RideFailure.rateLimited;
      await tapText(tester, 'Get new prices');
      expect(find.textContaining('Too many requests'), findsOneWidget);
      await tapText(tester, 'Try again');
      expect(find.text('EGP 85'), findsOneWidget);
    });

    testWidgets('are checked when the phone wakes up', (tester) async {
      var now = DateTime(2026, 12, 27, 12);
      await withClock(Clock(() => now), () async {
        await prices(tester);
        now = now.add(const Duration(minutes: 6));
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(find.textContaining('held for 5 minutes'), findsOneWidget);
      });
    });

    testWidgets('can be asked for again after a failure', (tester) async {
      await prices(tester, failure: RideFailure.network);
      expect(find.text("We couldn't get the prices"), findsOneWidget);
      await tapText(tester, 'Try again');
      expect(find.text('EGP 85'), findsOneWidget);
    });

    testWidgets('send the rider back when the pickup is outside', (
      tester,
    ) async {
      await prices(tester, failure: RideFailure.pickupOutsideArea);
      expect(find.text("We don't pick up there yet"), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      await tapText(tester, 'Change places');
      expect(find.text('Plan your ride'), findsOneWidget);
      expect(find.text('See prices'), findsOneWidget);
    });
  });

  group('saved places', () {
    Future<void> openPlaces(
      WidgetTester tester,
      FakeRideRepository rides,
    ) async {
      await openRider(tester, location: atMaadi(), rides: rides);
      await tapText(tester, 'Account');
      await tapText(tester, 'Saved places');
    }

    testWidgets('adds home, then a named place', (tester) async {
      final rides = FakeRideRepository();
      await openPlaces(tester, rides);
      expect(find.textContaining('Save home, work'), findsOneWidget);

      await tapText(tester, 'Add a place');
      await tapText(tester, 'Save place');
      expect(find.text('Choose the address.'), findsOneWidget);
      await tapText(tester, 'Search for a place or address');
      await type(tester, 'Address', 'road');
      await tapText(tester, '12 Road 9');
      await tapText(tester, 'Use this place');
      await tapText(tester, 'Save place');
      expect(rides.calls.last, 'savePlace home - 12 Road 9');

      await tapText(tester, 'Add a place');
      // There is one home, so it isn't offered twice.
      expect(find.byType(Radio<SavedPlaceKind>), findsNWidgets(2));
      await tapText(tester, 'Another place');
      await tapText(tester, 'Search for a place or address');
      await tapText(tester, 'Pick on the map');
      await tapText(tester, 'Use this place');
      await tapText(tester, 'Save place');
      expect(find.textContaining('1 to 40'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '  Gym ');
      await tapText(tester, 'Save place');
      expect(rides.calls.last, 'savePlace other Gym 12 Road 9');
      expect(find.text('Gym'), findsOneWidget);
    });

    testWidgets('changes and deletes one, after asking', (tester) async {
      final rides = FakeRideRepository(
        saved: [saved(SavedPlaceKind.other, name: 'Gym')],
      );
      await openPlaces(tester, rides);
      await tapText(tester, 'Gym');
      await tester.enterText(find.byType(TextField), 'Club');
      rides.nextFailure = RideFailure.network;
      await tapText(tester, 'Save place');
      expect(find.textContaining('No connection'), findsOneWidget);
      await tapText(tester, 'Save place');
      expect(find.text('Club'), findsOneWidget);

      await tapText(tester, 'Club');
      await tapText(tester, 'Delete place');
      expect(find.text('Delete Club?'), findsOneWidget);
      await tapText(tester, 'Keep it');
      expect(rides.saved, hasLength(1));
      await tapText(tester, 'Delete place');
      await tapText(tester, 'Delete place');
      expect(rides.saved, isEmpty);
      expect(find.textContaining('Save home, work'), findsOneWidget);
    });

    testWidgets('loads again after a failure', (tester) async {
      final rides = FakeRideRepository(saved: [saved(SavedPlaceKind.home)])
        ..nextFailure = RideFailure.network;
      await openPlaces(tester, rides);
      expect(find.textContaining('No connection'), findsOneWidget);
      expect(find.text('Add a place'), findsNothing);
      await tapText(tester, 'Try again');
      expect(find.text('12 Road 9'), findsOneWidget);
    });

    testWidgets('disappear for the next person', (tester) async {
      final account = FakeAccountRepository.ready();
      final rides = FakeRideRepository(saved: [saved(SavedPlaceKind.home)]);
      await openRider(
        tester,
        location: atMaadi(),
        rides: rides,
        account: account,
      );
      expect(find.text('12 Road 9'), findsOneWidget);
      account.endSession();
      await tester.pumpAndSettle();
      rides.saved.clear();
      await tapText(tester, 'Continue in English');
      await tester.enterText(find.byType(TextField), '01012345678');
      await tapText(tester, 'Send code');
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump();
      await tapText(tester, 'Continue');
      expect(find.text(home), findsOneWidget);
      expect(find.text('12 Road 9'), findsNothing);
    });
  });

  // T-UI-1 for the new screens.
  for (final arabic in [true, false]) {
    for (final brightness in Brightness.values) {
      testWidgets('is accessible in ${arabic ? 'ar' : 'en'}, '
          '${brightness.name}, at 200% text on a small phone', (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        String t(String en, String ar) => arabic ? ar : en;
        Future<void> check() async {
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        final rides = FakeRideRepository(
          saved: [
            saved(SavedPlaceKind.home),
            saved(SavedPlaceKind.other, name: 'Gym', place: ainSokhna),
          ],
        );
        final back = t('Back', 'رجوع');
        Future<void> goBack() async {
          await tester.tap(find.byTooltip(back).last);
          await tester.pumpAndSettle();
        }

        await openRider(
          tester,
          device: [Locale(arabic ? 'ar' : 'en')],
          rides: rides,
          location: FakeDeviceLocation(
            afterRequest: LocationAccess.granted,
            position: maadi,
          ),
        );
        await check();
        await tapText(tester, t('Allow location', 'اسمح بالموقع'));
        await check();
        await tapText(
          tester,
          t('Search for a place or address', 'دوّر على مكان أو عنوان'),
        );
        await check();
        await tapText(tester, 'Gym');
        await check();
        await tapText(tester, t('Choose another place', 'اختار مكان تاني'));
        await tapText(tester, t('Home', 'البيت'));
        await check();
        await tapText(tester, t('Set destination', 'حدد الوجهة'));
        await check();
        await tester.pump(const Duration(minutes: 6));
        await tester.pumpAndSettle();
        await check();
        await goBack();
        await check();
        await goBack();
        await tapText(tester, t('Account', 'حسابي'));
        await tapText(tester, t('Saved places', 'الأماكن المحفوظة'));
        await check();
        await tapText(tester, 'Gym');
        await check();
        await tapText(tester, t('Delete place', 'امسح المكان'));
        await check();
        await tapText(tester, t('Keep it', 'خلّيه محفوظ'));
        await goBack();
        await tapText(tester, t('Add a place', 'ضيف مكان'));
        await check();
        semantics.dispose();
      });

      testWidgets('is accessible when things go wrong in '
          '${arabic ? 'ar' : 'en'}, ${brightness.name}, '
          'at 200% text on a small phone', (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        String t(String en, String ar) => arabic ? ar : en;
        Future<void> check() async {
          expect(tester.takeException(), isNull);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }

        final rides = FakeRideRepository();
        final location = FakeDeviceLocation(access: LocationAccess.serviceOff);
        await openRider(
          tester,
          device: [Locale(arabic ? 'ar' : 'en')],
          rides: rides,
          location: location,
        );
        for (final access in [
          LocationAccess.serviceOff,
          LocationAccess.blocked,
          LocationAccess.granted,
        ]) {
          location.access = access;
          await tester.tap(
            find.byTooltip(t('Show my location', 'وريني مكاني')),
          );
          await tester.pumpAndSettle();
          await check();
          await tapText(tester, t('Not now', 'مش دلوقتي'));
        }

        final search = t(
          'Search for a place or address',
          'دوّر على مكان أو عنوان',
        );
        final pickup = t('Pickup', 'مكان الركوب');
        await tapText(tester, search);
        await type(tester, pickup, 'nowhere');
        await check();
        rides.nextFailure = RideFailure.network;
        await type(tester, pickup, 'sokhna');
        await check();
        await type(tester, pickup, 'sokh');
        await check();
        await tapText(tester, 'Ain Sokhna');
        await check();
        await tapText(tester, t('Choose another place', 'اختار مكان تاني'));
        await type(tester, pickup, 'road');
        await tapText(tester, '12 Road 9');
        await check();
        await tapText(tester, t('Set pickup', 'حدد مكان الركوب'));
        await type(tester, t('Destination', 'الوجهة'), 'tahrir');
        await tapText(tester, 'Tahrir Square');
        rides.nextFailure = RideFailure.network;
        await tapText(tester, t('Set destination', 'حدد الوجهة'));
        await check();

        for (var i = 0; i < 2; i++) {
          await tester.tap(find.byTooltip(t('Back', 'رجوع')).last);
          await tester.pumpAndSettle();
        }
        await tapText(tester, t('Account', 'حسابي'));
        await tapText(tester, t('Saved places', 'الأماكن المحفوظة'));
        await check();
        await tapText(tester, t('Add a place', 'ضيف مكان'));
        await tapText(tester, search);
        await check();
        await type(tester, t('Address', 'العنوان'), 'sokhna');
        await tapText(tester, 'Ain Sokhna');
        await check();
        semantics.dispose();
      });
    }
  }
}
