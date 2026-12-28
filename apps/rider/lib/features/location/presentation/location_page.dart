import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/location_controller.dart';

/// Says why the app wants the location, before the phone asks.
class LocationPage extends ConsumerStatefulWidget {
  const LocationPage({super.key});

  @override
  ConsumerState<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends ConsumerState<LocationPage> {
  var _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    await action();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final location = ref.read(locationProvider.notifier);
    return StatusView(
      icon: LucideIcons.locateFixed,
      title: text.locationTitle,
      message: text.locationBody,
      actions: [
        FilledButton(
          onPressed: _busy ? null : () => _run(location.allow),
          child: Text(text.allowLocation),
        ),
        TextButton(
          onPressed: _busy
              ? null
              : () => _run(() async {
                  final router = GoRouter.of(context);
                  await location.skip();
                  router.push('/plan').ignore();
                }),
          child: Text(text.enterPickupMyself),
        ),
      ],
    );
  }
}
