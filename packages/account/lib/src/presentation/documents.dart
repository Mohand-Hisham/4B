import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Links to the terms and the privacy policy.
class DocumentLinks extends StatelessWidget {
  const DocumentLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    void open(Widget page) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page));
    return RowCard(
      children: [
        ListRow(
          icon: LucideIcons.fileText,
          title: text.termsTitle,
          onTap: () => open(const _TermsPage()),
        ),
        ListRow(
          icon: LucideIcons.shieldCheck,
          title: text.privacyTitle,
          onTap: () => open(const _PrivacyPage()),
        ),
      ],
    );
  }
}

class _TermsPage extends StatelessWidget {
  const _TermsPage();

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return _DocumentPage(
      title: text.termsTitle,
      sections: [
        (text.termsTitle, text.termsIntro),
        (text.termsAccount, text.draftSection),
        (text.termsTrips, text.draftSection),
      ],
    );
  }
}

class _PrivacyPage extends StatelessWidget {
  const _PrivacyPage();

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return _DocumentPage(
      title: text.privacyTitle,
      sections: [
        (text.privacySaved, text.privacySavedBody),
        (text.privacyUse, text.draftSection),
        (text.privacyChoices, text.draftSection),
      ],
    );
  }
}

class _DocumentPage extends StatelessWidget {
  const _DocumentPage({required this.title, required this.sections});

  final String title;
  final List<(String, String)> sections;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final styles = Theme.of(context).textTheme;
    return FourBPage(
      title: title,
      onBack: () => Navigator.of(context).pop(),
      backTooltip: text.back,
      children: [
        Notice(text.draftNotice, tone: Tone.warning),
        for (final (heading, body) in sections) ...[
          const SizedBox(height: FourBSpacing.s24),
          Semantics(
            header: true,
            child: Text(heading, style: styles.titleLarge),
          ),
          const SizedBox(height: FourBSpacing.s8),
          Text(
            body,
            style: styles.bodyMedium?.copyWith(
              color: FourBColors.of(context).textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
