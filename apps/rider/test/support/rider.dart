import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:fourb_testing/fourb_testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:rider/app/app.dart';
import 'package:rider/features/location/application/location_controller.dart';
import 'package:rider/features/places/application/places.dart';
import 'package:rider/features/places/presentation/map_view.dart';

const maadi = DevicePosition(GeoPoint(29.9602, 31.2569), accuracyM: 12);

/// Stands in for the map, which needs a phone. It remembers what it was told.
class FakeMap extends StatelessWidget {
  const FakeMap(this.scene, {this.onMoved, super.key});

  final MapScene scene;
  final ValueChanged<GeoPoint>? onMoved;

  @override
  Widget build(BuildContext context) =>
      ColoredBox(color: FourBColors.of(context).mapLand);
}

/// The map on the top page.
FakeMap topMap(WidgetTester tester) =>
    tester.widget<FakeMap>(find.byType(FakeMap).last);

Future<void> openRider(
  WidgetTester tester, {
  List<Locale> device = const [Locale('en')],
  AppEnvironment environment = AppEnvironment.prod,
  FakeAccountRepository? account,
  FakeRideRepository? rides,
  FakeDeviceLocation? location,
}) async {
  tester.platformDispatcher.localesTestValue = device;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        accountAppProvider.overrideWithValue(AccountApp.rider),
        accountRepositoryProvider.overrideWithValue(
          account ?? FakeAccountRepository.ready(),
        ),
        rideRepositoryProvider.overrideWithValue(rides ?? FakeRideRepository()),
        deviceLocationProvider.overrideWithValue(
          location ?? FakeDeviceLocation(),
        ),
        mapViewProvider.overrideWithValue(
          (context, scene, {onMoved}) => FakeMap(scene, onMoved: onMoved),
        ),
      ],
      child: RiderApp(environment: environment),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  // Typing can enable a button, which shows on the next frame.
  await tester.pump();
  await tester.ensureVisible(find.text(text).last);
  await tester.pump();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}
