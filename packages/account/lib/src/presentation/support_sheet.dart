import 'package:flutter/services.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Shows how to reach support. Tapping the address copies it, which also works
/// on a phone without an email app.
Future<void> showSupportSheet(BuildContext context, {required String email}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SupportSheet(email: email),
    );

class _SupportSheet extends StatefulWidget {
  const _SupportSheet({required this.email});

  final String email;

  @override
  State<_SupportSheet> createState() => _SupportSheetState();
}

class _SupportSheetState extends State<_SupportSheet> {
  var _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.email));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          FourBSpacing.screenEdge,
          0,
          FourBSpacing.screenEdge,
          FourBSpacing.s16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                text.contactSupport,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: FourBSpacing.s8),
            ListRow(
              icon: LucideIcons.mail,
              title: text.supportEmail,
              // Email addresses read left to right in Arabic too.
              subtitle: Text(widget.email, textDirection: TextDirection.ltr),
              trailing: Icon(
                LucideIcons.copy,
                size: 20,
                semanticLabel: text.copy,
              ),
              onTap: _copy,
              inCard: false,
            ),
            if (_copied)
              Semantics(
                liveRegion: true,
                child: FieldMessage(text.supportEmailCopied),
              ),
          ],
        ),
      ),
    );
  }
}
