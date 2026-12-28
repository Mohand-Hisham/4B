import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/driver_setup_controller.dart';
import 'secure_screen.dart';
import 'setup_form.dart';
import 'setup_text.dart';

/// D08 during setup, and D42 once the application was sent.
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key});

  @override
  Widget build(BuildContext context) => SecureScreen(
    child: SetupLoaded(builder: (_, setup) => _Documents(setup)),
  );
}

class _Documents extends ConsumerStatefulWidget {
  const _Documents(this.setup);

  final DriverSetup setup;

  @override
  ConsumerState<_Documents> createState() => _DocumentsState();
}

class _DocumentsState extends ConsumerState<_Documents> with SetupForm {
  Future<void> _submit() async {
    final sent = await send(
      widget.setup,
      ref.read(driverSetupProvider.notifier).submit,
    );
    if (sent && mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final setup = widget.setup;
    final draft = setup.status == DriverStatus.draft;
    // A rejected applicant can look, but not change anything.
    final readOnly =
        setup.status == DriverStatus.rejected ||
        setup.status == DriverStatus.suspended;
    void open(DocumentKind kind) => context.push('/documents/${kind.name}');

    final list = RowCard(
      children: [
        for (final document in setup.documents)
          ListRow(
            icon: LucideIcons.fileText,
            title: document.kind.title(text),
            subtitle: Text(document.subtitle(context, setup)),
            chip: document.chip(text, setup),
            dangerIcon:
                document.state == DocumentState.rejected ||
                document.state == DocumentState.expired,
            onTap: readOnly ? null : () => open(document.kind),
          ),
      ],
    );

    if (draft) {
      return page(
        title: text.yourDocumentsTitle,
        submitLabel: text.sendForReview,
        onSubmit: setup.readyToSubmit ? _submit : null,
        children: [
          Notice(text.documentsNotice, tone: Tone.info),
          const SizedBox(height: FourBSpacing.s16),
          list,
        ],
      );
    }

    DriverDocument? first(DocumentState state) => setup.documents
        .where((document) => document.state == state)
        .firstOrNull;
    final expired = first(DocumentState.expired);
    final expiring = first(DocumentState.expiring);
    final replace = expired ?? expiring;
    return FourBPage(
      title: text.documentsTitle,
      onBack: leave,
      backTooltip: text.back,
      children: [
        if (!readOnly && replace != null) ...[
          if (expired != null)
            Notice(
              text.replaceExpired(expired.kind.inSentence(text)),
              tone: Tone.danger,
            )
          else
            Notice(
              text.replaceBefore(
                replace.kind.inSentence(text),
                dayText(context, replace.expiresOn!),
              ),
              tone: Tone.warning,
            ),
          const SizedBox(height: FourBSpacing.s16),
        ],
        list,
        if (!readOnly && replace != null) ...[
          const SizedBox(height: FourBSpacing.s24),
          const Spacer(),
          FilledButton(
            onPressed: () => open(replace.kind),
            child: Text(text.replaceDocument(replace.kind.inSentence(text))),
          ),
        ],
      ],
    );
  }
}
