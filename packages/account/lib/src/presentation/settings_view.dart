import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/theme_mode_controller.dart';
import 'documents.dart';

class SettingsView extends ConsumerWidget {
  const SettingsView({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    // Shows what is on screen, also while the app follows the device.
    final dark = Theme.of(context).brightness == Brightness.dark;
    void setDark(bool value) =>
        ref.read(themeModeControllerProvider.notifier).choose(dark: value);
    return FourBPage(
      title: text.settingsTitle,
      onBack: onBack,
      backTooltip: text.back,
      children: [
        RowCard(
          children: [
            ListRow(
              icon: LucideIcons.globe,
              title: text.languageLabel,
              value: arabic ? text.languageArabic : text.languageEnglish,
              onTap: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const _LanguageSheet(),
              ),
            ),
            ListRow(
              icon: LucideIcons.moon,
              title: text.darkMode,
              trailing: Switch(value: dark, onChanged: setDark),
              onTap: () => setDark(!dark),
            ),
          ],
        ),
        const SizedBox(height: FourBSpacing.s16),
        const DocumentLinks(),
      ],
    );
  }
}

class _LanguageSheet extends ConsumerWidget {
  const _LanguageSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final styles = Theme.of(context).textTheme;
    final current = Localizations.localeOf(context).languageCode;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          FourBSpacing.screenEdge,
          0,
          FourBSpacing.screenEdge,
          FourBSpacing.s16,
        ),
        child: RadioGroup<String>(
          groupValue: current,
          onChanged: (code) {
            if (code == null) return;
            Navigator.of(context).pop();
            ref.read(localeControllerProvider.notifier).choose(Locale(code));
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(text.languageLabel, style: styles.titleMedium),
              ),
              const SizedBox(height: FourBSpacing.s8),
              for (final (code, name) in [
                ('ar', text.languageArabic),
                ('en', text.languageEnglish),
              ])
                RadioListTile<String>(
                  value: code,
                  title: Text(name, style: styles.labelLarge),
                  controlAffinity: ListTileControlAffinity.trailing,
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
