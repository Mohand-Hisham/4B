import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_controller.dart';
import 'documents.dart';
import 'failure_text.dart';
import 'form_view.dart';

/// Asks for the name and for consent, once for each app and document version.
class RegistrationView extends ConsumerStatefulWidget {
  const RegistrationView({required this.account, super.key});

  final Account account;

  @override
  ConsumerState<RegistrationView> createState() => _RegistrationViewState();
}

class _RegistrationViewState extends ConsumerState<RegistrationView> {
  late final _name = TextEditingController(text: widget.account.displayName);
  bool _agreed = false;
  bool _submitted = false;
  bool _busy = false;
  AccountFailure? _failure;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = tidyDisplayName(_name.text);
    setState(() => _submitted = true);
    if (name == null || !_agreed || _busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    final controller = ref.read(accountControllerProvider.notifier);
    AccountFailure? failure;
    try {
      await controller.register(
        account: widget.account,
        displayName: name,
        languageCode: Localizations.localeOf(context).languageCode,
      );
    } on AccountFailure catch (error) {
      failure = error;
      // Both mean that what is on screen is out of date.
      if (error == AccountFailure.documentsOutdated ||
          error == AccountFailure.suspended) {
        await controller.refresh();
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failure = failure;
      if (failure == AccountFailure.documentsOutdated) {
        _agreed = false;
        _submitted = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final nameInvalid = _submitted && tidyDisplayName(_name.text) == null;
    return FormView(
      title: text.createAccountTitle,
      heading: text.registerTitle,
      body: switch (ref.watch(accountAppProvider)) {
        AccountApp.rider => text.registerRiderBody,
        AccountApp.driver => text.registerDriverBody,
      },
      submitLabel: text.saveAccount,
      onSubmit: _busy ? null : _submit,
      onBack: () {
        if (!_busy) ref.read(accountControllerProvider.notifier).signOut();
      },
      // Going back from here signs out, so the button says so.
      backTooltip: text.signOut,
      error: _failure?.describe(text),
      secondary: const [
        SizedBox(height: FourBSpacing.s24),
        DocumentLinks(),
      ],
      children: [
        FourBTextField(
          label: text.nameLabel,
          controller: _name,
          error: nameInvalid ? text.nameInvalid : null,
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          inputFormatters: [LengthLimitingTextInputFormatter(80)],
          onChanged: (_) {
            if (_submitted) setState(() {});
          },
        ),
        const SizedBox(height: FourBSpacing.s12),
        CheckRow(
          label: text.consentLabel,
          value: _agreed,
          onChanged: _busy ? null : (value) => setState(() => _agreed = value),
        ),
        if (_submitted && !_agreed)
          FieldMessage(text.consentMissing, isError: true),
      ],
    );
  }
}
