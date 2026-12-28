import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../location/application/location_controller.dart';
import '../../location/presentation/locate.dart';
import '../../places/application/place_search.dart';
import '../../places/application/places.dart';
import '../../places/presentation/place_page.dart';
import '../../places/presentation/place_suggestions.dart';
import '../../places/presentation/place_text.dart';

/// Chooses where a trip starts and ends. With a [destination], it opens the map
/// to check that one first.
class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({this.destination, super.key});

  final Place? destination;

  @override
  ConsumerState<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends ConsumerState<PlanPage> {
  late final _pickup = _End(PlaceRole.pickup, _focused);
  late final _destination = _End(PlaceRole.destination, _focused);

  /// The field that the results are for.
  late _End _active = _destination;

  /// Whether the pickup follows the phone until the rider chooses another one.
  var _followsPhone = true;

  /// Counts the taps on "Use my location", and goes up when the rider does
  /// something else first. A late position then changes nothing.
  var _locating = 0;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(locationProvider.notifier).refresh().ignore();
      if (widget.destination case final destination?) {
        _choose(_destination, destination);
      } else {
        final location = ref.read(locationProvider).value;
        final hasPosition =
            (location?.finding ?? false) ||
            (location?.position?.isPrecise ?? false);
        (hasPosition ? _destination : _pickup).focus.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _pickup.dispose();
    _destination.dispose();
    super.dispose();
  }

  void _focused(_End end) {
    if (!end.focus.hasFocus) {
      // Half a search is no place.
      if (end == _pickup) _syncPickup();
      _show(end);
      return;
    }
    end.text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: end.text.text.length,
    );
    if (end == _active) return;
    _stopLocating();
    ref.read(placeSearchProvider.notifier).clear();
    setState(() => _active = end);
  }

  void _show(_End end) =>
      end.text.text = end.place?.oneLine(AppLocalizations.of(context)) ?? '';

  /// Takes the pickup that the phone suggests, or none when there is none.
  void _syncPickup() {
    final suggested = ref.read(suggestedPickupProvider(languageOf(context)));
    if (_followsPhone && !suggested.isLoading) _set(_pickup, suggested.value);
  }

  void _stopLocating() {
    _locating++;
    if (_busy) setState(() => _busy = false);
  }

  void _set(_End end, Place? place) {
    setState(() => end.place = place);
    _show(end);
  }

  /// Checks [place] on the map, and goes on when it is right.
  Future<void> _choose(_End end, [Place? place]) async {
    _stopLocating();
    FocusScope.of(context).unfocus();
    final chosen = await confirmPlace(context, end.role, place: place);
    if (!mounted) return;
    if (chosen == null) {
      // The results belong to text that is no longer there.
      ref.read(placeSearchProvider.notifier).clear();
      end.focus.requestFocus();
      return;
    }
    if (end == _pickup) _followsPhone = false;
    _set(end, chosen);
    ref.read(placeSearchProvider.notifier).clear();
    await _next();
  }

  Future<void> _useMyLocation() async {
    final request = ++_locating;
    setState(() => _busy = true);
    final position = await locate(context, ref);
    if (!mounted || request != _locating) return;
    if (position == null) return setState(() => _busy = false);
    if (!position.isPrecise) {
      // Close, but the rider has to put the pin in the right spot.
      return _choose(_pickup, null);
    }
    _followsPhone = true;
    final place = await ref.read(
      suggestedPickupProvider(languageOf(context)).future,
    );
    if (!mounted || request != _locating) return;
    setState(() => _busy = false);
    if (place == null) return;
    _set(_pickup, place);
    ref.read(placeSearchProvider.notifier).clear();
    await _next();
  }

  /// Shows the prices, or moves to the field that is still empty.
  Future<void> _next() async {
    final pickup = _pickup.place;
    final destination = _destination.place;
    if (pickup == null || destination == null) {
      (pickup == null ? _pickup : _destination).focus.requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    await context.push<void>(
      '/rides',
      extra: (pickup: pickup.point, destination: destination.point),
    );
  }

  void _search(String value, {bool now = false}) {
    _stopLocating();
    ref
        .read(placeSearchProvider.notifier)
        .search(value, languageCode: languageOf(context), now: now);
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    ref.listen(suggestedPickupProvider(languageOf(context)), (_, _) {
      final shown = _pickup.place?.oneLine(text) ?? '';
      // Not while the rider types another one. It follows when they leave.
      final typing = _pickup.focus.hasFocus && _pickup.text.text != shown;
      if (!typing) _syncPickup();
    });
    final finding =
        ref.watch(suggestedPickupProvider(languageOf(context))).isLoading ||
        (ref.watch(locationProvider).value?.finding ?? false);

    Widget field(
      _End end,
      String label,
      IconData icon,
      String hint, {
      Color? iconColor,
    }) => FourBTextField(
      label: label,
      controller: end.text,
      focusNode: end.focus,
      icon: icon,
      iconColor: iconColor,
      hint: hint,
      textInputAction: TextInputAction.search,
      onChanged: _search,
      onSubmitted: (value) => _search(value, now: true),
    );

    return FourBPage(
      title: text.planTitle,
      onBack: () => context.canPop() ? context.pop() : context.go('/'),
      backTooltip: text.back,
      children: [
        field(
          _pickup,
          text.pickup,
          LucideIcons.locateFixed,
          finding && _followsPhone
              ? text.findingLocation
              : text.searchPlaceHint,
          iconColor: FourBColors.of(context).textSecondary,
        ),
        const SizedBox(height: FourBSpacing.s16),
        field(
          _destination,
          text.destination,
          LucideIcons.search,
          text.searchPlaceHint,
        ),
        const SizedBox(height: FourBSpacing.s12),
        if (_active == _pickup && ref.watch(placeSearchProvider) == null)
          ListRow(
            icon: LucideIcons.locateFixed,
            title: _busy ? text.findingLocation : text.useMyLocation,
            onTap: _busy ? null : _useMyLocation,
            inCard: false,
          ),
        PlaceSuggestions(onChosen: (place) => _choose(_active, place)),
        const SizedBox(height: FourBSpacing.s24),
        const Spacer(),
        if (_pickup.place != null && _destination.place != null) ...[
          FilledButton(onPressed: _next, child: Text(text.seePrices)),
          const SizedBox(height: FourBSpacing.s8),
        ],
        OutlinedButton(
          onPressed: () => _choose(_active),
          child: Text(text.pickOnMap),
        ),
      ],
    );
  }
}

/// One of the two fields.
class _End {
  _End(this.role, void Function(_End end) onFocus) {
    focus.addListener(() => onFocus(this));
  }

  final PlaceRole role;
  final text = TextEditingController();
  final focus = FocusNode();
  Place? place;

  void dispose() {
    focus.dispose();
    text.dispose();
  }
}
