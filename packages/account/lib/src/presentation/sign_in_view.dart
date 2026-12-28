import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../application/sign_in_controller.dart';
import 'failure_text.dart';
import 'form_view.dart';
import 'welcome_view.dart';

/// Welcomes the person, then asks for the phone number and for the code.
class SignInView extends ConsumerWidget {
  const SignInView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(
      signInControllerProvider.select((state) => state.step),
    );
    return PopScope(
      canPop: step == SignInStep.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(signInControllerProvider.notifier).goBack();
      },
      child: switch (step) {
        SignInStep.welcome => const WelcomeView(),
        SignInStep.phone => const _PhoneForm(),
        SignInStep.code => const _CodeForm(),
      },
    );
  }
}

class _PhoneForm extends ConsumerStatefulWidget {
  const _PhoneForm();

  @override
  ConsumerState<_PhoneForm> createState() => _PhoneFormState();
}

class _PhoneFormState extends ConsumerState<_PhoneForm> {
  late final _phone = TextEditingController(
    text: ref.read(signInControllerProvider).phone?.local,
  );
  bool _invalid = false;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    final phone = EgyptianMobile.tryParse(_phone.text);
    setState(() => _invalid = phone == null);
    if (phone != null) {
      ref.read(signInControllerProvider.notifier).requestCode(phone);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final state = ref.watch(signInControllerProvider);
    final controller = ref.read(signInControllerProvider.notifier);
    return FormView(
      title: text.signInTitle,
      heading: text.phoneTitle,
      body: text.phoneBody,
      submitLabel: text.sendCode,
      onSubmit: state.busy ? null : _submit,
      onBack: controller.goBack,
      error: state.failure?.describe(text),
      children: [
        FourBTextField(
          label: text.phoneLabel,
          controller: _phone,
          prefix: '+20',
          hint: text.phoneHint,
          helper: text.phoneHelper,
          error: _invalid ? text.phoneInvalid : null,
          alwaysLeftToRight: true,
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.telephoneNumber],
          onChanged: (_) {
            if (_invalid) setState(() => _invalid = false);
            controller.dismissFailure();
          },
          onSubmitted: (_) => _submit(),
        ),
      ],
    );
  }
}

class _CodeForm extends ConsumerStatefulWidget {
  const _CodeForm();

  @override
  ConsumerState<_CodeForm> createState() => _CodeFormState();
}

class _CodeFormState extends ConsumerState<_CodeForm> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit() {
    final code = parseLoginCode(_code.text);
    if (code != null) {
      ref.read(signInControllerProvider.notifier).confirmCode(code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final state = ref.watch(signInControllerProvider);
    final controller = ref.read(signInControllerProvider.notifier);
    // Isolates keep the number in order inside Arabic text.
    final phone = '\u2066${state.phone?.display ?? ''}\u2069';
    return ListenableBuilder(
      listenable: _code,
      builder: (context, _) => FormView(
        title: text.signInTitle,
        heading: text.codeTitle,
        body: text.codeBody(phone),
        submitLabel: text.confirmCode,
        onSubmit: state.busy || parseLoginCode(_code.text) == null
            ? null
            : _submit,
        onBack: controller.goBack,
        error: state.failure?.describe(text),
        secondary: [
          const SizedBox(height: FourBSpacing.s8),
          _ResendButton(
            resendAt: state.resendAt,
            onPressed: state.busy
                ? null
                : () => controller.requestCode(state.phone!),
          ),
        ],
        footer: [
          TextButton(
            onPressed: state.busy ? null : controller.goBack,
            child: Text(text.changeNumber),
          ),
        ],
        children: [
          CodeField(
            label: text.codeLabel,
            controller: _code,
            toWesternDigits: westernDigits,
            hasError: switch (state.failure) {
              AccountFailure.codeInvalid || AccountFailure.codeExpired => true,
              _ => false,
            },
            onChanged: (_) => controller.dismissFailure(),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
    );
  }
}

/// Counts down to the moment the server accepts another request.
class _ResendButton extends StatefulWidget {
  const _ResendButton({required this.resendAt, required this.onPressed});

  final DateTime? resendAt;
  final VoidCallback? onPressed;

  @override
  State<_ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends State<_ResendButton> {
  Timer? _timer;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(_ResendButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resendAt != widget.resendAt) _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    _seconds = _remaining();
    if (_seconds <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _seconds = _remaining());
      if (_seconds <= 0) timer.cancel();
    });
  }

  /// Read from the clock, because timers stop while the app is in the background.
  int _remaining() {
    final resendAt = widget.resendAt;
    if (resendAt == null) return 0;
    return (resendAt.difference(clock.now()).inMilliseconds / 1000).ceil();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    if (_seconds <= 0) {
      return TextButton(
        onPressed: widget.onPressed,
        child: Text(text.resendCode),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: controlHeight),
      child: Center(
        child: Text(
          text.resendWait(_seconds),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.labelLarge
              ?.copyWith(color: FourBColors.of(context).textSecondary),
        ),
      ),
    );
  }
}
