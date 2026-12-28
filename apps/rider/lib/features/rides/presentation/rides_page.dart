import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../places/presentation/map_view.dart';
import '../../places/presentation/place_text.dart';
import '../application/quotes.dart';

/// The route and the price of each kind of ride.
class RidesPage extends ConsumerStatefulWidget {
  const RidesPage({required this.ends, super.key});

  final TripEnds ends;

  @override
  ConsumerState<RidesPage> createState() => _RidesPageState();
}

class _RidesPageState extends ConsumerState<RidesPage> {
  VehicleType? _selected;
  late final AppLifecycleListener _lifecycle;

  QuotesController get _controller =>
      ref.read(quotesProvider(widget.ends).notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => _controller.checkExpiry(),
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
    final (:pickup, :destination) = widget.ends;
    final quotes = ref.watch(quotesProvider(widget.ends));
    final route = quotes.value?.fares.route ?? const <GeoPoint>[];
    return MapSheetView(
      onBack: context.pop,
      backTooltip: text.back,
      attribution: const MapAttribution(),
      map: ref.watch(mapViewProvider)(
        context,
        MapScene(
          pickup: pickup,
          destination: destination,
          route: route,
          focus: [pickup, destination, ...route],
        ),
      ),
      children: switch (quotes) {
        AsyncValue(isLoading: true) => [
          _title(context, text.chooseRide),
          const SizedBox(height: FourBSpacing.s24),
          Center(
            child: CircularProgressIndicator(
              semanticsLabel: text.loadingPrices,
            ),
          ),
          const SizedBox(height: FourBSpacing.s24),
        ],
        // Before the value: after a failure, the old prices are still there.
        AsyncValue(value: final value?, error: null) => _options(
          context,
          value,
        ),
        AsyncValue(:final error) => _failed(
          context,
          error is RideFailure ? error : RideFailure.unknown,
        ),
      },
    );
  }

  Widget _title(BuildContext context, String title) => Semantics(
    header: true,
    child: Text(title, style: Theme.of(context).textTheme.titleMedium),
  );

  List<Widget> _options(BuildContext context, Quotes quotes) {
    final text = AppLocalizations.of(context);
    final (:fares, :expired) = quotes;
    final selected = _selected ?? fares.options.firstOrNull?.type;
    return [
      _title(context, text.chooseRide),
      const SizedBox(height: FourBSpacing.s16),
      if (expired) ...[
        Semantics(
          liveRegion: true,
          child: Notice(
            text.pricesExpired(fares.validFor.inMinutes),
            tone: Tone.info,
          ),
        ),
        const SizedBox(height: FourBSpacing.s16),
        FilledButton(
          onPressed: _controller.reload,
          child: Text(text.getNewPrices),
        ),
      ] else ...[
        for (final option in fares.options) ...[
          VehicleOption(
            picture: switch (option.type) {
              VehicleType.economy => VehiclePicture.economy,
              VehicleType.comfort => VehiclePicture.comfort,
              VehicleType.motorbike => VehiclePicture.motorbike,
            },
            title: switch (option.type) {
              VehicleType.economy => text.rideEconomy,
              VehicleType.comfort => text.rideComfort,
              VehicleType.motorbike => text.rideMotorbike,
            },
            subtitle: text.seats(option.type == VehicleType.motorbike ? 1 : 4),
            price: text.price(option.fare.display),
            selected: option.type == selected,
            onTap: () => setState(() => _selected = option.type),
          ),
          const SizedBox(height: FourBSpacing.s16),
        ],
        Notice(text.testPrices, tone: Tone.info),
      ],
    ];
  }

  List<Widget> _failed(BuildContext context, RideFailure failure) {
    final text = AppLocalizations.of(context);
    // Trying again can't change these.
    final placesWrong = const {
      RideFailure.pickupOutsideArea,
      RideFailure.destinationOutsideArea,
      RideFailure.placesTooClose,
      RideFailure.noRoute,
    }.contains(failure);
    return [
      _title(context, switch (failure) {
        RideFailure.pickupOutsideArea => text.outsidePickupTitle,
        RideFailure.destinationOutsideArea => text.outsideTitle,
        _ => text.pricesErrorTitle,
      }),
      const SizedBox(height: FourBSpacing.s16),
      Semantics(
        liveRegion: true,
        child: Notice(failure.describe(text), tone: Tone.warning),
      ),
      const SizedBox(height: FourBSpacing.s16),
      if (!placesWrong) ...[
        FilledButton(onPressed: _controller.reload, child: Text(text.retry)),
        const SizedBox(height: FourBSpacing.s8),
        TextButton(onPressed: context.pop, child: Text(text.changePlaces)),
      ] else
        FilledButton(onPressed: context.pop, child: Text(text.changePlaces)),
    ];
  }
}
