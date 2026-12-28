import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../location/presentation/locate.dart';
import '../application/places.dart';
import 'place_text.dart';

/// Adds a saved place, or changes or deletes [saved].
class EditPlacePage extends ConsumerStatefulWidget {
  const EditPlacePage({this.saved, super.key});

  final SavedPlace? saved;

  @override
  ConsumerState<EditPlacePage> createState() => _EditPlacePageState();
}

class _EditPlacePageState extends ConsumerState<EditPlacePage> {
  late final _name = TextEditingController(text: widget.saved?.name);

  /// Home and work exist once, so they can be added only while they are free.
  late final List<SavedPlaceKind> _free = [
    for (final kind in SavedPlaceKind.values)
      if (kind == SavedPlaceKind.other ||
          !(ref.read(savedPlacesProvider).value ?? const <SavedPlace>[]).any(
            (saved) => saved.kind == kind,
          ))
        kind,
  ];
  late SavedPlaceKind _kind = widget.saved?.kind ?? _free.first;
  late Place? _place = widget.saved?.place;
  var _busy = false;
  var _deleting = false;

  /// Whether the person already tried to save, so errors may show.
  var _tried = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _send(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    RideFailure? failure;
    try {
      await action();
    } on RideFailure catch (thrown) {
      failure = thrown;
    }
    if (!mounted) return;
    if (failure == null) return context.pop();
    setState(() {
      _busy = false;
      _error = failure!.describe(AppLocalizations.of(context));
    });
  }

  Future<void> _chooseAddress() async {
    final place = await context.push<Place>('/places/search');
    if (place != null && mounted) setState(() => _place = place);
  }

  void _save() {
    final text = AppLocalizations.of(context);
    final place = _place;
    final name = _kind == SavedPlaceKind.other
        ? tidyPlaceName(_name.text)
        : null;
    if (place == null || (_kind == SavedPlaceKind.other && name == null)) {
      return setState(() => _tried = true);
    }
    _send(
      () => ref
          .read(savedPlacesProvider.notifier)
          .save(
            id: widget.saved?.id,
            kind: _kind,
            name: name,
            // The server needs something to show for it.
            place: Place(
              id: place.id,
              name: place.title(text),
              address: place.address,
              point: place.point,
              inArea: place.inArea,
            ),
          ),
    );
  }

  Future<void> _delete(SavedPlace saved) async {
    final text = AppLocalizations.of(context);
    final sure = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ActionSheet(
        title: text.deletePlaceTitle(saved.title(text)),
        body: text.deletePlaceBody,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: FourBColors.of(context).danger,
              foregroundColor: FourBColors.of(context).statusOn,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(text.deletePlace),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(text.keepPlace),
          ),
        ],
      ),
    );
    if ((sure ?? false) && mounted) {
      _deleting = true;
      await _send(
        () => ref.read(savedPlacesProvider.notifier).delete(saved.id),
      );
      _deleting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final saved = widget.saved;
    final place = _place;
    return PopScope(
      canPop: !_busy,
      child: FourBPage(
        title: saved == null ? text.addPlace : text.editPlace,
        onBack: _busy ? () {} : context.pop,
        backTooltip: text.back,
        children: [
          if (saved == null)
            RadioGroup<SavedPlaceKind>(
              groupValue: _kind,
              onChanged: (kind) => setState(() => _kind = kind ?? _kind),
              child: Column(
                children: [
                  for (final kind in _free)
                    ListRow(
                      icon: kind.icon,
                      title: kind.title(text),
                      trailing: Radio(value: kind),
                      onTap: () => setState(() => _kind = kind),
                      inCard: false,
                    ),
                ],
              ),
            )
          else if (_kind != SavedPlaceKind.other)
            ListRow(icon: _kind.icon, title: _kind.title(text), inCard: false),
          const SizedBox(height: FourBSpacing.s16),
          if (_kind == SavedPlaceKind.other) ...[
            FourBTextField(
              label: text.placeNameLabel,
              controller: _name,
              hint: text.placeNameHint,
              textCapitalization: TextCapitalization.sentences,
              error: _tried && tidyPlaceName(_name.text) == null
                  ? text.placeNameInvalid
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: FourBSpacing.s16),
          ],
          PickerField(
            label: text.addressLabel,
            icon: LucideIcons.search,
            placeholder: text.searchPlaceHint,
            value: place == null
                ? null
                : [
                    place.title(text),
                    if (place.address.isNotEmpty) place.address,
                  ].join('\n'),
            error: _tried && place == null ? text.addressMissing : null,
            onTap: _busy ? null : _chooseAddress,
          ),
          if (_error case final error?) ...[
            const SizedBox(height: FourBSpacing.s16),
            FieldMessage(error, isError: true),
          ],
          const SizedBox(height: FourBSpacing.s24),
          const Spacer(),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy && !_deleting ? text.saving : text.savePlace),
          ),
          if (saved != null) ...[
            const SizedBox(height: FourBSpacing.s8),
            TextButton(
              onPressed: _busy ? null : () => _delete(saved),
              style: TextButton.styleFrom(
                foregroundColor: FourBColors.of(context).danger,
              ),
              child: Text(text.deletePlace),
            ),
          ],
        ],
      ),
    );
  }
}
