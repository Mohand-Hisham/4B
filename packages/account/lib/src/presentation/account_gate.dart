import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_controller.dart';
import 'account_scaffold.dart';
import 'failure_text.dart';
import 'registration_view.dart';
import 'sign_in_view.dart';

/// Shows [child] only to a signed-in, registered and active person.
///
/// This decides what is on screen. The server checks every request itself.
class AccountGate extends ConsumerStatefulWidget {
  const AccountGate({
    required this.environment,
    required this.child,
    super.key,
  });

  final AppEnvironment environment;
  final Widget child;

  @override
  ConsumerState<AccountGate> createState() => _AccountGateState();
}

class _AccountGateState extends ConsumerState<AccountGate> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(accountControllerProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final controller = ref.read(accountControllerProvider.notifier);
    final signOut = TextButton(
      onPressed: controller.signOut,
      child: Text(text.signOut),
    );
    final account = ref.watch(accountControllerProvider);
    final app = ref.watch(accountAppProvider);

    final Widget body;
    if (account.isLoading) {
      body = Center(
        child: CircularProgressIndicator(semanticsLabel: text.loadingAccount),
      );
    } else if (account.hasError) {
      final error = account.error;
      body = StatusView(
        icon: Icons.cloud_off_outlined,
        title: text.accountErrorTitle,
        message: (error is AccountFailure ? error : AccountFailure.unknown)
            .describe(text),
        actions: [
          FilledButton(
            onPressed: () => ref.invalidate(accountControllerProvider),
            child: Text(text.retry),
          ),
          signOut,
        ],
      );
    } else if (account.value case final value?) {
      switch (value.stageIn(app)) {
        case AccountStage.ready:
          return widget.child;
        case AccountStage.registration:
          body = RegistrationView(account: value);
        case AccountStage.suspended:
          body = StatusView(
            icon: Icons.block_outlined,
            title: text.suspendedTitle,
            message: text.suspendedBody,
            actions: [signOut],
          );
      }
    } else {
      body = const SignInView();
    }
    return AccountScaffold(environment: widget.environment, body: body);
  }
}
