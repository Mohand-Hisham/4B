import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/place_search.dart';
import 'place_page.dart';
import 'place_suggestions.dart';
import 'place_text.dart';

/// Finds the address of a saved place, and answers with it.
class PlaceSearchPage extends ConsumerStatefulWidget {
  const PlaceSearchPage({super.key});

  @override
  ConsumerState<PlaceSearchPage> createState() => _PlaceSearchPageState();
}

class _PlaceSearchPageState extends ConsumerState<PlaceSearchPage> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _confirm([Place? place]) async {
    final chosen = await confirmPlace(context, PlaceRole.saved, place: place);
    if (chosen != null && mounted) context.pop(chosen);
  }

  void _search(String value, {bool now = false}) => ref
      .read(placeSearchProvider.notifier)
      .search(value, languageCode: languageOf(context), now: now);

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return FourBPage(
      title: text.addressLabel,
      onBack: context.pop,
      backTooltip: text.back,
      children: [
        FourBTextField(
          label: text.addressLabel,
          controller: _text,
          icon: LucideIcons.search,
          hint: text.searchPlaceHint,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onChanged: _search,
          onSubmitted: (value) => _search(value, now: true),
        ),
        const SizedBox(height: FourBSpacing.s12),
        PlaceSuggestions(onChosen: _confirm, showSaved: false),
        const SizedBox(height: FourBSpacing.s24),
        const Spacer(),
        OutlinedButton(onPressed: _confirm, child: Text(text.pickOnMap)),
      ],
    );
  }
}
