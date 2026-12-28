import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:material_ui/material_ui.dart';

double contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  final (high, low) = la > lb ? (la, lb) : (lb, la);
  return (high + 0.05) / (low + 0.05);
}

void main() {
  for (final (name, theme, c) in [
    ('light', FourBTheme.light(), FourBColors.light),
    ('dark', FourBTheme.dark(), FourBColors.dark),
  ]) {
    test('$name colours meet the WCAG AA contrast for text', () {
      final s = theme.colorScheme;
      for (final (pair, foreground, background) in [
        ('primary', s.onPrimary, s.primary),
        ('primaryContainer', s.onPrimaryContainer, s.primaryContainer),
        ('secondary', s.onSecondary, s.secondary),
        ('secondaryContainer', s.onSecondaryContainer, s.secondaryContainer),
        ('surface', s.onSurface, s.surface),
        ('error', s.onError, s.error),
        ('pressed button', c.brandOn, c.brandPressed),
        for (final (surface, color) in [
          ('page', c.surfacePage),
          ('card', c.surfaceCard),
          ('sheet', c.surfaceSheet),
        ]) ...[
          ('primary text on $surface', c.textPrimary, color),
          ('secondary text on $surface', c.textSecondary, color),
          ('text button on $surface', c.textBrand, color),
          ('error on $surface', c.danger, color),
        ],
        ('field text', c.textPrimary, c.surfaceField),
        ('placeholder', c.textPlaceholder, c.surfaceField),
        ('success', c.success, c.successSubtle),
        ('warning', c.warning, c.warningSubtle),
        ('danger', c.danger, c.dangerSubtle),
        ('info', c.info, c.infoSubtle),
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
                OutlinedButton(onPressed: () {}, child: const Text('C')),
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
