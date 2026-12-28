import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/driver_setup_controller.dart';
import 'setup_form.dart';
import 'setup_text.dart';

/// D06: the driver's full name, date of birth and area.
class DetailsPage extends StatelessWidget {
  const DetailsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      SetupLoaded(builder: (_, setup) => _DetailsForm(setup));
}

class _DetailsForm extends ConsumerStatefulWidget {
  const _DetailsForm(this.setup);

  final DriverSetup setup;

  @override
  ConsumerState<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<_DetailsForm> with SetupForm {
  late final _name = TextEditingController(
    text: widget.setup.details?.fullName,
  );
  late var _birthDate = widget.setup.details?.dateOfBirth;
  late var _area = widget.setup.details?.area;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => tried = true);
    final name = tidyFullName(_name.text);
    final (birthDate, area) = (_birthDate, _area);
    if (name == null || birthDate == null || area == null) return;
    final saved = await send(
      widget.setup,
      () => ref
          .read(driverSetupProvider.notifier)
          .saveDetails(
            DriverDetails(fullName: name, dateOfBirth: birthDate, area: area),
          ),
    );
    if (saved && mounted) context.pushReplacement('/vehicle');
  }

  Future<void> _chooseBirthDate() async {
    final latest = latestBirthDate(widget.setup.today, widget.setup.minAge);
    final day = await chooseDay(
      current: _birthDate,
      start: latest,
      first: latestBirthDate(widget.setup.today, 100),
      last: latest,
      mode: DatePickerMode.year,
    );
    if (day != null && mounted) setState(() => _birthDate = day);
  }

  Future<void> _chooseArea() async {
    final text = AppLocalizations.of(context);
    final area = await showChoiceSheet<DriverArea>(
      context,
      title: text.areaPlaceholder,
      children: [
        Builder(
          builder: (context) => RadioGroup<DriverArea>(
            groupValue: _area,
            onChanged: (area) => Navigator.of(context).pop(area),
            child: Column(
              children: [
                for (final area in DriverArea.values)
                  RadioListTile(
                    value: area,
                    // Choosing the same one again closes the list too.
                    toggleable: area == _area,
                    title: Text(
                      area.title(text),
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    controlAffinity: ListTileControlAffinity.trailing,
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
    if (area != null && mounted) setState(() => _area = area);
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final birthDate = _birthDate;
    return page(
      title: text.detailsTitle,
      submitLabel: text.saveAndContinue,
      onSubmit: _submit,
      children: [
        FourBTextField(
          label: text.fullNameLabel,
          controller: _name,
          error: tried && tidyFullName(_name.text) == null
              ? text.fullNameInvalid
              : null,
          keyboardType: TextInputType.name,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          inputFormatters: [LengthLimitingTextInputFormatter(120)],
          onChanged: (_) {
            if (tried) setState(() {});
          },
        ),
        const SizedBox(height: FourBSpacing.s16),
        PickerField(
          label: text.birthDateLabel,
          icon: LucideIcons.calendar,
          placeholder: text.chooseDate,
          value: birthDate == null ? null : dayText(context, birthDate),
          helper: text.birthDateHelper(widget.setup.minAge),
          error: tried && birthDate == null ? text.dateMissing : null,
          onTap: busy ? null : _chooseBirthDate,
        ),
        const SizedBox(height: FourBSpacing.s16),
        PickerField(
          label: text.areaLabel,
          icon: LucideIcons.mapPin,
          placeholder: text.areaPlaceholder,
          value: _area?.title(text),
          error: tried && _area == null ? text.areaMissing : null,
          onTap: busy ? null : _chooseArea,
        ),
      ],
    );
  }
}
