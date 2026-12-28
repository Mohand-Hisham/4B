import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/location_controller.dart';

/// Finds the phone, or explains in a sheet why it can't. Null when it can't.
Future<DevicePosition?> locate(BuildContext context, WidgetRef ref) async {
  final location = ref.read(locationProvider.notifier);
  final state = await location.locate();
  if (state == null || !context.mounted) return null;
  if (state.position case final position?) return position;
  // The person just said no, and knows why.
  if (state.access == LocationAccess.denied) return null;
  final act = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _LocationSheet(state.access),
  );
  if (!(act ?? false)) return null;
  if (state.access == LocationAccess.granted) {
    return context.mounted ? locate(context, ref) : null;
  }
  await location.openSettings();
  return null;
}

/// The round button on a map.
class LocateButton extends ConsumerStatefulWidget {
  const LocateButton({required this.onLocated, super.key});

  final ValueChanged<DevicePosition> onLocated;

  @override
  ConsumerState<LocateButton> createState() => _LocateButtonState();
}

class _LocateButtonState extends ConsumerState<LocateButton> {
  var _busy = false;

  @override
  Widget build(BuildContext context) => MapButton(
    icon: LucideIcons.locateFixed,
    tooltip: AppLocalizations.of(context).showMyLocation,
    onPressed: _busy
        ? null
        : () async {
            setState(() => _busy = true);
            final position = await locate(context, ref);
            if (!mounted) return;
            setState(() => _busy = false);
            if (position != null) widget.onLocated(position);
          },
  );
}

class _LocationSheet extends StatelessWidget {
  const _LocationSheet(this.access);

  final LocationAccess access;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final (title, body) = switch (access) {
      LocationAccess.serviceOff => (
        text.locationOffTitle,
        text.locationOffBody,
      ),
      LocationAccess.blocked || LocationAccess.denied => (
        text.locationBlockedTitle,
        text.locationBlockedBody,
      ),
      LocationAccess.granted => (
        text.locationNotFoundTitle,
        text.locationNotFoundBody,
      ),
    };
    return ActionSheet(
      title: title,
      body: body,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(
            access == LocationAccess.granted ? text.retry : text.openSettings,
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(text.notNow),
        ),
      ],
    );
  }
}

/// A question or an explanation with buttons, in a bottom sheet.
class ActionSheet extends StatelessWidget {
  const ActionSheet({
    required this.title,
    required this.body,
    required this.actions,
    super.key,
  });

  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme;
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
              child: Text(title, style: style.titleMedium),
            ),
            const SizedBox(height: FourBSpacing.s8),
            Text(
              body,
              style: style.bodyLarge?.copyWith(
                color: FourBColors.of(context).textSecondary,
              ),
            ),
            const SizedBox(height: FourBSpacing.s24),
            for (final (index, action) in actions.indexed) ...[
              if (index > 0) const SizedBox(height: FourBSpacing.s8),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
