import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (high, low) = la > lb ? (la, lb) : (lb, la);
  return (high + 0.05) / (low + 0.05);
}

void main() {
  for (final (name, theme) in [
    ('light', FourBTheme.light()),
    ('dark', FourBTheme.dark()),
  ]) {
    test('$name colours meet the WCAG AA contrast for text', () {
      final c = theme.colorScheme;
      for (final (pair, foreground, background) in [
        ('primary', c.onPrimary, c.primary),
        ('primaryContainer', c.onPrimaryContainer, c.primaryContainer),
        ('secondary', c.onSecondary, c.secondary),
        ('secondaryContainer', c.onSecondaryContainer, c.secondaryContainer),
        ('surface', c.onSurface, c.surface),
        ('text button', c.primary, c.surface),
        ('error', c.onError, c.error),
      ]) {
        expect(
          contrast(foreground, background),
          greaterThanOrEqualTo(4.5),
          reason: pair,
        );
      }
    });

    testWidgets('$name buttons are at least 48 dp', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Column(
              children: [
                FilledButton(onPressed: () {}, child: const Text('A')),
                TextButton(onPressed: () {}, child: const Text('B')),
              ],
            ),
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });
  }

  testWidgets('StatusView keeps all text reachable at 200% on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final message = 'A long message that needs room. ' * 8;
    await tester.pumpWidget(
      MaterialApp(
        theme: FourBTheme.light(),
        home: Scaffold(
          body: StatusView(
            icon: Icons.route_outlined,
            title: 'A heading',
            message: message,
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(StatusView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(find.text(message)).dy, lessThanOrEqualTo(480));
  });
}
