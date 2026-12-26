import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_domain/fourb_domain.dart';

import 'account_controller.dart';

/// How long the server makes a phone wait between codes.
const resendDelay = Duration(seconds: 60);

enum SignInStep { welcome, phone, code }

class SignInState {
  const SignInState({
    this.step = SignInStep.welcome,
    this.phone,
    this.resendAt,
    this.busy = false,
    this.failure,
  });

  final SignInStep step;

  /// The number the last code went to.
  final EgyptianMobile? phone;
  final DateTime? resendAt;
  final bool busy;
  final AccountFailure? failure;
}

final signInControllerProvider =
    NotifierProvider.autoDispose<SignInController, SignInState>(
      SignInController.new,
    );

class SignInController extends Notifier<SignInState> {
  @override
  SignInState build() => const SignInState();

  void start() => state = SignInState(
    step: SignInStep.phone,
    phone: state.phone,
    resendAt: state.resendAt,
  );

  Future<void> requestCode(EgyptianMobile phone) async {
    if (state.busy) return;
    final before = state;
    final resendAt = before.resendAt;
    if (phone == before.phone &&
        resendAt != null &&
        resendAt.isAfter(clock.now())) {
      // The last code is still on its way. Asking again would only be refused.
      state = SignInState(
        step: SignInStep.code,
        phone: phone,
        resendAt: resendAt,
      );
      return;
    }
    await _run(before, () async {
      await ref.read(accountRepositoryProvider).requestCode(phone);
      return SignInState(
        step: SignInStep.code,
        phone: phone,
        resendAt: clock.now().add(resendDelay),
      );
    });
  }

  Future<void> confirmCode(String code) async {
    final before = state;
    if (before.busy || before.phone == null) return;
    await _run(before, () async {
      await ref
          .read(accountRepositoryProvider)
          .confirmCode(before.phone!, code);
      return _with(before);
    });
  }

  /// Returns to the step before this one.
  void goBack() {
    if (state.busy) return;
    state = SignInState(
      step: state.step == SignInStep.code
          ? SignInStep.phone
          : SignInStep.welcome,
      phone: state.phone,
      resendAt: state.resendAt,
    );
  }

  /// Hides the last error, once the person changes what it was about.
  void dismissFailure() {
    if (state.failure != null) state = _with(state);
  }

  Future<void> _run(
    SignInState before,
    Future<SignInState> Function() action,
  ) async {
    state = _with(before, busy: true);
    SignInState after;
    try {
      after = await action();
    } on AccountFailure catch (failure) {
      after = _with(before, failure: failure);
    }
    // Signing in removes this screen while the last call is still returning.
    if (ref.mounted) state = after;
  }

  static SignInState _with(
    SignInState state, {
    bool busy = false,
    AccountFailure? failure,
  }) => SignInState(
    step: state.step,
    phone: state.phone,
    resendAt: state.resendAt,
    busy: busy,
    failure: failure,
  );
}
