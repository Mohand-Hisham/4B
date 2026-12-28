import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  WidgetController.hitTestWarningShouldBeFatal = true;

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    double scale = 1,
    TextDirection direction = TextDirection.ltr,
    bool dark = false,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? FourBTheme.dark() : FourBTheme.light(),
        builder: (_, child) =>
            Directionality(textDirection: direction, child: child!),
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  const map = Key('map');
  Widget sheet({int rows = 2, VoidCallback? onBack}) => MapSheetView(
    map: const ColoredBox(key: map, color: Colors.white),
    pin: const MapMarkerView(MapMarker.destination),
    attribution: const Text('Sources'),
    action: MapButton(
      icon: LucideIcons.locate,
      tooltip: 'Locate',
      onPressed: () {},
    ),
    onBack: onBack ?? () {},
    backTooltip: 'Back',
    children: [
      for (var i = 0; i < rows; i++)
        ListRow(icon: LucideIcons.mapPin, title: 'Place $i', inCard: false),
    ],
  );

  group('MapSheetView', () {
    for (final direction in TextDirection.values) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('keeps the map in view, ${direction.name} at $scale', (
          tester,
        ) async {
          final semantics = tester.ensureSemantics();
          await show(
            tester,
            sheet(rows: 12),
            scale: scale,
            direction: direction,
          );
          expect(tester.takeException(), isNull);

          // At least a quarter stays free. The map goes 28 below the edge of the
          // sheet.
          expect(
            tester.getSize(find.byKey(map)).height,
            greaterThanOrEqualTo(640 * 0.25 + 28),
          );
          expect(
            tester.getRect(find.byTooltip('Back')).bottom,
            lessThan(tester.getRect(find.byTooltip('Locate')).top),
          );
          expect(
            tester.getCenter(find.byType(MapMarkerView)),
            tester.getCenter(find.byKey(map)),
          );
          final back = tester.getCenter(find.byTooltip('Back')).dx;
          final locate = tester.getCenter(find.byTooltip('Locate')).dx;
          expect(back < locate, direction == TextDirection.ltr);
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

          await tester.scrollUntilVisible(find.text('Place 11'), 200);
          expect(find.text('Place 11').hitTestable(), findsOneWidget);
          semantics.dispose();
        });
      }
    }

    testWidgets('gives the map the room that a short sheet leaves', (
      tester,
    ) async {
      await show(tester, sheet(rows: 1));
      expect(tester.getSize(find.byKey(map)).height, greaterThan(400));
    });

    testWidgets('has a back button only when there is a way back', (
      tester,
    ) async {
      var backs = 0;
      await show(tester, sheet(onBack: () => backs++));
      await tester.tap(find.byTooltip('Back'));
      expect(backs, 1);
      await show(
        tester,
        const MapSheetView(map: SizedBox.expand(), children: [Text('Sheet')]),
      );
      expect(find.byType(MapButton), findsNothing);
    });

    testWidgets('shows status icons that stand out from the map', (
      tester,
    ) async {
      for (final dark in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        await show(tester, sheet(), dark: dark);
        expect(
          SystemChrome.latestStyle!.statusBarIconBrightness,
          // The map is light in both themes.
          Brightness.dark,
        );
      }
    });
  });

  group('VehicleOption', () {
    Widget option({required bool selected, VoidCallback? onTap}) => Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: VehicleOption(
          picture: VehiclePicture.economy,
          title: 'Car',
          subtitle: '4 seats',
          price: 'EGP 85',
          selected: selected,
          onTap: onTap ?? () {},
        ),
      ),
    );

    testWidgets('reads as one choice, and tells whether it is chosen', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final selected in [true, false]) {
        await show(tester, option(selected: selected));
        expect(
          tester.getSemantics(find.text('Car')),
          isSemantics(
            label: 'Car\n4 seats\nEGP 85',
            hasCheckedState: true,
            isChecked: selected,
            isInMutuallyExclusiveGroup: true,
            hasTapAction: true,
          ),
        );
      }
      semantics.dispose();
    });

    testWidgets('can be tapped anywhere', (tester) async {
      var taps = 0;
      await show(tester, option(selected: false, onTap: () => taps++));
      await tester.tapAt(
        tester.getTopLeft(find.byType(VehicleOption)) + const Offset(20, 20),
      );
      expect(taps, 1);
    });

    testWidgets('moves the price below the name when text is large', (
      tester,
    ) async {
      await show(tester, option(selected: true));
      double top(String text) => tester.getTopLeft(find.text(text)).dy;
      expect(top('EGP 85'), lessThan(top('4 seats')));
      for (final direction in TextDirection.values) {
        await show(
          tester,
          option(selected: true),
          scale: 2,
          direction: direction,
        );
        expect(tester.takeException(), isNull);
        expect(top('EGP 85'), greaterThan(top('4 seats')));
      }
    });

    testWidgets('draws every vehicle in both themes', (tester) async {
      for (final dark in [false, true]) {
        for (final picture in VehiclePicture.values) {
          await show(
            tester,
            Scaffold(
              body: VehicleOption(
                picture: picture,
                title: 'Ride',
                subtitle: 'Seats',
                price: 'EGP 1',
                selected: false,
                onTap: () {},
              ),
            ),
            dark: dark,
          );
          expect(tester.takeException(), isNull);
        }
      }
    });
  });

  testWidgets('markers become pictures as sharp as the screen', (tester) async {
    await tester.runAsync(() async {
      for (final marker in MapMarker.values) {
        for (final scale in [1.0, 2.625]) {
          final bytes = await marker.toPng(FourBColors.light, scale);
          final codec = await ui.instantiateImageCodec(bytes);
          final image = (await codec.getNextFrame()).image;
          expect(image.width, (marker.size * scale).ceil());
          expect(image.height, image.width);
        }
      }
    });
  });

  testWidgets('a text field can start with an icon', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await show(
      tester,
      Scaffold(
        body: FourBTextField(
          label: 'Destination',
          controller: controller,
          icon: LucideIcons.search,
          autofocus: true,
        ),
      ),
      direction: TextDirection.rtl,
    );
    expect(
      tester.getCenter(find.byIcon(LucideIcons.search)).dx,
      greaterThan(300),
    );
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('a picker works without a label', (tester) async {
    var taps = 0;
    await show(
      tester,
      Scaffold(
        body: PickerField(
          icon: LucideIcons.search,
          placeholder: 'Search',
          onTap: () => taps++,
        ),
      ),
    );
    await tester.tap(find.text('Search'));
    expect(taps, 1);
  });
}
