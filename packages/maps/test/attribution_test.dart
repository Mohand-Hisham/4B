import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('links to every source over https', () {
    expect(mapSources.map((source) => source.$1), [
      'OpenStreetMap',
      'OpenMapTiles',
      'OpenFreeMap',
      'Geoapify',
    ]);
    for (final (_, link) in mapSources) {
      expect(link.scheme, 'https');
    }
  });

  for (final language in ['ar', 'en']) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('names every source in $language at $scale', (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await tester.pumpWidget(
          MaterialApp(
            theme: FourBTheme.light(),
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const Scaffold(
              body: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: MapAttribution(),
              ),
            ),
          ),
        );
        for (final (name, _) in mapSources) {
          expect(find.textContaining(name), findsOneWidget);
        }
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

        await tester.tap(find.byType(MapAttribution));
        await tester.pumpAndSettle();
        expect(find.byType(ListRow), findsNWidgets(mapSources.length));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  }
}
