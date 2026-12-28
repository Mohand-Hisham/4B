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

  for (final (name, theme, _) in [
    ('light', FourBTheme.light(), FourBColors.light),
    ('dark', FourBTheme.dark(), FourBColors.dark),
  ]) {
    testWidgets(
      '$name status, picker and photo widgets are accessible at 200%',
      (tester) async {
        final semantics = tester.ensureSemantics();
        tester.view.physicalSize = const Size(360, 2400);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        final tapped = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: ListView(
                children: [
                  for (final tone in Tone.values) ...[
                    Notice('Notice ${tone.name}', tone: tone),
                    StatusChip(tone.name, tone: tone),
                  ],
                  ProgressCard(
                    current: 1,
                    steps: [
                      (
                        label: 'Your details',
                        value: 'Done',
                        onTap: () => tapped.add('step'),
                      ),
                      (label: 'Your vehicle', value: '3 min', onTap: null),
                      (label: 'Your documents', value: '5 min', onTap: null),
                    ],
                  ),
                  ListRow(
                    icon: Icons.description,
                    title: 'Driving licence',
                    subtitle: const Text('Sent today'),
                    chip: const StatusChip('In review', tone: Tone.info),
                    onTap: () => tapped.add('row'),
                  ),
                  PickerField(
                    label: 'Expiry date',
                    icon: Icons.calendar_today,
                    placeholder: 'Choose a date',
                    onTap: () => tapped.add('picker'),
                  ),
                  PhotoBox(
                    title: 'Front side',
                    hint: 'Take a photo or choose one',
                    added: false,
                    onTap: () => tapped.add('photo'),
                  ),
                ],
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        for (final text in [
          'Your details',
          'Driving licence',
          'Choose a date',
          'Front side',
        ]) {
          await tester.ensureVisible(find.text(text));
          await tester.tap(find.text(text));
        }
        expect(tapped, ['step', 'row', 'picker', 'photo']);
        // One stop for a screen reader, with the state in it.
        expect(
          tester.getSemantics(find.text('Driving licence')).label,
          allOf(contains('Sent today'), contains('In review')),
        );
        semantics.dispose();
      },
    );
  }
}
