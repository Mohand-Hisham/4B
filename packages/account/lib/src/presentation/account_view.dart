import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_controller.dart';

/// The Account tab. Each feature adds its own row when it is built.
class AccountView extends ConsumerWidget {
  const AccountView({
    required this.onOpenSettings,
    this.rows = const [],
    super.key,
  });

  final VoidCallback onOpenSettings;

  /// Rows of the app itself, above Settings.
  final List<Widget> rows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final name = ref.watch(
      accountControllerProvider.select((account) => account.value?.displayName),
    );
    final phone = ref.watch(accountRepositoryProvider).phone;
    return FourBPage(
      title: text.accountTab,
      children: [
        ListRow(
          icon: LucideIcons.user,
          title: name ?? '',
          // Phone numbers read left to right in Arabic too.
          subtitle: phone == null
              ? null
              : Text(phone.display, textDirection: TextDirection.ltr),
          inCard: false,
        ),
        const SizedBox(height: FourBSpacing.s12),
        RowCard(
          children: [
            ...rows,
            ListRow(
              icon: LucideIcons.settings,
              title: text.settingsTitle,
              onTap: onOpenSettings,
            ),
          ],
        ),
        const SizedBox(height: FourBSpacing.s12),
        ListRow(
          icon: LucideIcons.logOut,
          title: text.signOut,
          onTap: ref.read(accountControllerProvider.notifier).signOut,
          danger: true,
          directionalIcon: true,
          inCard: false,
        ),
      ],
    );
  }
}
