import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../location/application/location_controller.dart';
import '../../location/presentation/locate.dart';
import '../../location/presentation/location_page.dart';
import '../../places/application/places.dart';
import '../../places/presentation/map_view.dart';
import '../../places/presentation/place_suggestions.dart';

/// Whether home still asks for the location, on a screen without tabs.
bool homeFillsScreen(WidgetRef ref) => ref.watch(
  locationProvider.select((location) => location.value?.asksFirst ?? true),
);

/// The map, and where to go.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  static const _maxPlaces = 3;

  late final AppLifecycleListener _lifecycle;
  var _focusCount = 0;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(locationProvider.notifier).refresh().ignore(),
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
    final location = ref.watch(locationProvider).value;
    final saved = ref.watch(savedPlacesProvider).value ?? const <SavedPlace>[];
    if (location == null) return const SizedBox.expand();
    if (location.asksFirst) return const LocationPage();

    final name = ref.watch(
      accountControllerProvider.select((account) => account.value?.displayName),
    );
    final position = location.position?.point;
    return MapSheetView(
      map: ref.watch(mapViewProvider)(
        context,
        MapScene(
          position: position,
          focus: [?position],
          focusCount: _focusCount,
        ),
      ),
      attribution: const MapAttribution(),
      action: LocateButton(onLocated: (_) => setState(() => _focusCount++)),
      children: [
        Semantics(
          header: true,
          child: Text(
            text.whereTo(firstName(name ?? '')),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: FourBSpacing.s16),
        PickerField(
          icon: LucideIcons.search,
          placeholder: text.searchPlaceHint,
          onTap: () => context.push('/plan'),
        ),
        const SizedBox(height: FourBSpacing.s12),
        for (final (index, place) in saved.take(_maxPlaces).indexed) ...[
          if (index > 0) const SizedBox(height: FourBSpacing.s8),
          SavedPlaceRow(
            place,
            onTap: () => context.push('/plan', extra: place.place),
            inCard: false,
          ),
        ],
      ],
    );
  }
}
