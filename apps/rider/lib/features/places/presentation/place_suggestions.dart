import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/place_search.dart';
import '../application/places.dart';
import 'place_text.dart';

/// What to choose from under a search field: the results, or the saved places
/// while nothing is typed.
class PlaceSuggestions extends ConsumerWidget {
  const PlaceSuggestions({
    required this.onChosen,
    this.showSaved = true,
    super.key,
  });

  final ValueChanged<Place> onChosen;
  final bool showSaved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final results = ref.watch(placeSearchProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: switch (results) {
        null => [
          if (showSaved)
            for (final saved
                in ref.watch(savedPlacesProvider).value ??
                    const <SavedPlace>[]) ...[
              SavedPlaceRow(
                saved,
                onTap: () => onChosen(saved.place),
                inCard: false,
              ),
              const SizedBox(height: FourBSpacing.s8),
            ],
        ],
        AsyncValue(isLoading: true) => [
          const SizedBox(height: FourBSpacing.s12),
          FieldMessage(text.searching),
        ],
        AsyncValue(:final error?) => [
          const SizedBox(height: FourBSpacing.s12),
          FieldMessage((error as RideFailure).describe(text), isError: true),
        ],
        AsyncValue(:final value) when value == null || value.isEmpty => [
          const SizedBox(height: FourBSpacing.s12),
          Semantics(liveRegion: true, child: FieldMessage(text.noPlacesFound)),
        ],
        AsyncValue(:final value) => [
          for (final place in value ?? const <Place>[]) ...[
            ListRow(
              icon: LucideIcons.mapPin,
              title: place.title(text),
              subtitle: place.address.isEmpty ? null : Text(place.address),
              onTap: () => onChosen(place),
              inCard: false,
            ),
            const SizedBox(height: FourBSpacing.s8),
          ],
        ],
      },
    );
  }
}

class SavedPlaceRow extends StatelessWidget {
  const SavedPlaceRow(
    this.saved, {
    required this.onTap,
    this.inCard = true,
    super.key,
  });

  final SavedPlace saved;
  final VoidCallback onTap;
  final bool inCard;

  @override
  Widget build(BuildContext context) => ListRow(
    icon: saved.kind.icon,
    title: saved.title(AppLocalizations.of(context)),
    subtitle: Text(saved.place.name),
    onTap: onTap,
    inCard: inCard,
  );
}
