import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/places.dart';
import 'place_suggestions.dart';
import 'place_text.dart';

/// The row in Account.
class SavedPlacesRow extends StatelessWidget {
  const SavedPlacesRow({super.key});

  @override
  Widget build(BuildContext context) => ListRow(
    icon: LucideIcons.mapPin,
    title: AppLocalizations.of(context).savedPlaces,
    onTap: () => context.push('/places'),
  );
}

class SavedPlacesPage extends ConsumerWidget {
  const SavedPlacesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final places = ref.watch(savedPlacesProvider);
    return FourBPage(
      title: text.savedPlaces,
      onBack: () => context.canPop() ? context.pop() : context.go('/account'),
      backTooltip: text.back,
      children: [
        ...switch (places) {
          AsyncValue(value: final list?) when list.isEmpty => [
            Text(
              text.savedPlacesEmpty,
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: FourBColors.of(context).textSecondary),
            ),
          ],
          AsyncValue(value: final list?) => [
            RowCard(
              children: [
                for (final saved in list)
                  SavedPlaceRow(
                    saved,
                    onTap: () => context.push('/places/edit', extra: saved),
                  ),
              ],
            ),
          ],
          AsyncValue(:final error?) when !places.isLoading => [
            Notice(
              error is RideFailure ? error.describe(text) : text.errorUnknown,
              tone: Tone.danger,
            ),
            const SizedBox(height: FourBSpacing.s16),
            OutlinedButton(
              onPressed: () => ref.invalidate(savedPlacesProvider),
              child: Text(text.retry),
            ),
          ],
          _ => [
            const Spacer(),
            Center(
              child: CircularProgressIndicator(
                semanticsLabel: text.savedPlacesLoading,
              ),
            ),
          ],
        },
        const SizedBox(height: FourBSpacing.s24),
        const Spacer(),
        if (places.hasValue)
          FilledButton(
            onPressed: () => context.push('/places/edit'),
            child: Text(text.addPlace),
          ),
      ],
    );
  }
}
