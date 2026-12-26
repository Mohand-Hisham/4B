import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'account_gate.dart';
import 'account_view.dart';
import 'settings_view.dart';

/// The routes both apps share: [home] and Account as tabs, and Settings.
///
/// Every screen sits behind the gate, so no route opens without an account.
GoRouter createAccountRouter({
  required AppEnvironment environment,
  required Widget home,
}) {
  late final GoRouter router;
  return router = GoRouter(
    routes: [
      ShellRoute(
        builder: (context, state, child) => AccountGate(
          environment: environment,
          // The next person starts at home, not where the last one stopped.
          onSignedOut: () => router.go('/'),
          child: child,
        ),
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => _Tabs(shell: shell),
            branches: [
              StatefulShellBranch(
                routes: [GoRoute(path: '/', builder: (_, _) => home)],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/account',
                    builder: (context, _) => AccountView(
                      onOpenSettings: () => context.push('/settings'),
                    ),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/settings',
            builder: (context, _) => SettingsView(
              onBack: () =>
                  context.canPop() ? context.pop() : context.go('/account'),
            ),
          ),
        ],
      ),
    ],
  );
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: FourBColors.of(context).borderSubtle),
          ),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: shell.goBranch,
          destinations: [
            NavigationDestination(
              icon: const Icon(LucideIcons.house),
              label: text.homeTab,
            ),
            NavigationDestination(
              icon: const Icon(LucideIcons.user),
              label: text.accountTab,
            ),
          ],
        ),
      ),
    );
  }
}
