import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../location/application/location_controller.dart';
import '../../location/presentation/locate.dart';
import '../application/places.dart';
import 'map_view.dart';
import 'place_text.dart';

/// What a place on the map is for.
enum PlaceRole { pickup, destination, saved }

/// Opens the map to check [place], or to pick one when it is null. Answers null
/// when the person went back.
Future<Place?> confirmPlace(
  BuildContext context,
  PlaceRole role, {
  Place? place,
}) => context.push<Place>('/place/${role.name}', extra: place);

/// Checks a place on the map. The pin stays in the middle, and moving the map
/// under it picks another point.
class PlacePage extends ConsumerStatefulWidget {
  const PlacePage({required this.role, this.place, super.key});

  final PlaceRole role;
  final Place? place;

  @override
  ConsumerState<PlacePage> createState() => _PlacePageState();
}

class _PlacePageState extends ConsumerState<PlacePage> {
  /// The middle of Cairo, when nothing better is known.
  static const _cairo = GeoPoint(30.0444, 31.2357);

  late GeoPoint _point =
      widget.place?.point ??
      ref.read(locationProvider).value?.position?.point ??
      _cairo;

  /// What the map was last told to show.
  late GeoPoint _focus = _point;
  var _focusCount = 0;

  /// Null while its address is on the way.
  late Place? _place = widget.place;
  RideFailure? _failure;

  /// Counts the questions, so a slow answer can't replace a newer one.
  var _questions = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_place == null && _questions == 0) _describe();
  }

  Future<void> _describe() async {
    final question = ++_questions;
    final point = _point;
    Place place;
    RideFailure? failure;
    try {
      place = await ref
          .read(rideRepositoryProvider)
          .describe(point, languageCode: languageOf(context));
    } on RideFailure catch (thrown) {
      failure = thrown;
      place = unnamedPlace(point);
    }
    if (!mounted || question != _questions) return;
    setState(() {
      _place = place;
      _failure = failure;
    });
  }

  void _move(GeoPoint point) {
    setState(() {
      _point = point;
      _place = null;
      _failure = null;
    });
    _describe();
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final role = widget.role;
    final place = _place;
    final outside = place != null && !place.inArea;
    final position = ref.watch(
      locationProvider.select((location) => location.value?.position?.point),
    );
    return MapSheetView(
      onBack: context.pop,
      backTooltip: text.back,
      map: ref.watch(mapViewProvider)(
        context,
        MapScene(position: position, focus: [_focus], focusCount: _focusCount),
        onMoved: _move,
      ),
      pin: MapMarkerView(
        role == PlaceRole.pickup ? MapMarker.pickup : MapMarker.destination,
      ),
      attribution: const MapAttribution(),
      action: LocateButton(
        onLocated: (position) {
          setState(() {
            _focus = position.point;
            _focusCount++;
          });
          _move(position.point);
        },
      ),
      children: [
        Semantics(
          header: true,
          child: Text(switch (role) {
            PlaceRole.pickup when outside => text.outsidePickupTitle,
            _ when outside => text.outsideTitle,
            PlaceRole.pickup => text.confirmPickupTitle,
            _ => text.confirmPlaceTitle,
          }, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: FourBSpacing.s12),
        Semantics(
          liveRegion: true,
          child: ListRow(
            icon: LucideIcons.mapPin,
            title: place?.title(text) ?? text.findingAddress,
            subtitle: Text(
              outside
                  ? text.outsideArea
                  : place == null || place.address.isEmpty
                  ? text.moveMapHint
                  : place.address,
            ),
            inCard: false,
          ),
        ),
        const SizedBox(height: FourBSpacing.s12),
        if (outside) ...[
          Notice(switch (role) {
            PlaceRole.pickup => text.outsidePickupNotice,
            PlaceRole.destination => text.outsideDestinationNotice,
            PlaceRole.saved => text.outsidePlaceNotice,
          }, tone: Tone.warning),
          const SizedBox(height: FourBSpacing.s16),
          FilledButton(
            onPressed: context.pop,
            child: Text(text.chooseAnotherPlace),
          ),
        ] else ...[
          if (_failure != null) ...[
            FieldMessage(text.addressNotFound),
            const SizedBox(height: FourBSpacing.s16),
          ],
          FilledButton(
            onPressed: place == null ? null : () => context.pop(place),
            child: Text(switch (role) {
              PlaceRole.pickup => text.setPickup,
              PlaceRole.destination => text.setDestination,
              PlaceRole.saved => text.usePlace,
            }),
          ),
          const SizedBox(height: FourBSpacing.s16),
          TextButton(onPressed: context.pop, child: Text(text.searchInstead)),
        ],
      ],
    );
  }
}
