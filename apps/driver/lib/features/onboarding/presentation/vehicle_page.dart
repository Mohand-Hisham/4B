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

/// D07 during setup, and D47 once the application was sent.
class VehiclePage extends StatelessWidget {
  const VehiclePage({super.key});

  @override
  Widget build(BuildContext context) =>
      SetupLoaded(builder: (_, setup) => _VehicleForm(setup));
}

class _VehicleForm extends ConsumerStatefulWidget {
  const _VehicleForm(this.setup);

  final DriverSetup setup;

  @override
  ConsumerState<_VehicleForm> createState() => _VehicleFormState();
}

class _VehicleFormState extends ConsumerState<_VehicleForm> with SetupForm {
  late final _old = widget.setup.vehicle?.details;
  late var _type = _old?.type ?? VehicleType.economy;
  late final _makeModel = TextEditingController(text: _old?.makeModel);
  late final _year = TextEditingController(text: _old?.year.toString());
  late final _colour = TextEditingController(text: _old?.colour);
  late final _plate = TextEditingController(text: _old?.plate);

  int get _lastYear => widget.setup.today.year + 1;

  @override
  void dispose() {
    for (final field in [_makeModel, _year, _colour, _plate]) {
      field.dispose();
    }
    super.dispose();
  }

  String? get _tidyMakeModel =>
      tidyText(_makeModel.text, minLength: 2, maxLength: 60);
  String? get _tidyColour =>
      tidyText(_colour.text, minLength: 2, maxLength: 30);
  int? get _tidyYear {
    final year = int.tryParse(westernDigits(_year.text).trim());
    return year == null || year < 1990 || year > _lastYear ? null : year;
  }

  /// What the form says, or null while a field is wrong.
  VehicleDetails? get _vehicle {
    final (makeModel, year) = (_tidyMakeModel, _tidyYear);
    final (colour, plate) = (_tidyColour, tidyPlate(_plate.text));
    return makeModel == null || year == null || colour == null || plate == null
        ? null
        : VehicleDetails(
            type: _type,
            makeModel: makeModel,
            year: year,
            colour: colour,
            plate: plate,
          );
  }

  /// Whether sending would tell the server anything new.
  bool get _changed {
    final (old, vehicle) = (widget.setup.vehicle, _vehicle);
    return old == null ||
        vehicle == null ||
        old.status == ReviewStatus.rejected ||
        vehicle.type != old.details.type ||
        vehicle.makeModel != old.details.makeModel ||
        vehicle.year != old.details.year ||
        vehicle.colour != old.details.colour ||
        vehicle.plate != old.details.plate;
  }

  Future<void> _submit() async {
    setState(() => tried = true);
    final vehicle = _vehicle;
    if (vehicle == null) return;
    final draft = widget.setup.status == DriverStatus.draft;
    final saved = await send(
      widget.setup,
      () => ref.read(driverSetupProvider.notifier).saveVehicle(vehicle),
    );
    if (!saved || !mounted) return;
    if (draft) {
      context.pushReplacement('/documents');
    } else {
      leave();
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final draft = widget.setup.status == DriverStatus.draft;
    final rejected = widget.setup.vehicle?.status == ReviewStatus.rejected
        ? widget.setup.vehicle?.rejectReason
        : null;

    Widget field(
      String label,
      TextEditingController controller,
      String? error, {
      required int limit,
      TextInputType? keyboardType,
      TextCapitalization capitalization = TextCapitalization.none,
      TextInputAction action = TextInputAction.next,
      String? helper,
    }) => Padding(
      padding: const EdgeInsets.only(top: FourBSpacing.s16),
      child: FourBTextField(
        label: label,
        controller: controller,
        error: tried ? error : null,
        helper: helper,
        keyboardType: keyboardType,
        textInputAction: action,
        textCapitalization: capitalization,
        inputFormatters: [LengthLimitingTextInputFormatter(limit)],
        onChanged: (_) => setState(() {}),
      ),
    );

    return page(
      title: draft ? text.vehicleTitle : text.editVehicleTitle,
      submitLabel: draft ? text.saveAndContinue : text.sendForReview,
      onSubmit: draft || _changed ? _submit : null,
      children: [
        if (rejected != null) ...[
          Notice(text.rejectedBecause(rejected), tone: Tone.danger),
          const SizedBox(height: FourBSpacing.s12),
        ],
        if (!draft) ...[
          Notice(text.editVehicleNotice, tone: Tone.warning),
          const SizedBox(height: FourBSpacing.s12),
        ],
        Semantics(
          container: true,
          label: text.vehicleTypeLabel,
          child: RadioGroup<VehicleType>(
            groupValue: _type,
            onChanged: (type) {
              if (type != null && !busy) setState(() => _type = type);
            },
            child: Column(
              children: [
                ChoiceRow(
                  value: VehicleType.economy,
                  icon: LucideIcons.car,
                  title: text.vehicleEconomy,
                  subtitle: text.vehicleEconomyBody,
                ),
                ChoiceRow(
                  value: VehicleType.comfort,
                  icon: LucideIcons.car,
                  title: text.vehicleComfort,
                  subtitle: text.vehicleComfortBody,
                ),
                ChoiceRow(
                  value: VehicleType.motorbike,
                  icon: LucideIcons.motorbike,
                  title: text.vehicleMotorbike,
                  subtitle: text.vehicleMotorbikeBody,
                ),
              ],
            ),
          ),
        ),
        field(
          text.makeModelLabel,
          _makeModel,
          _tidyMakeModel == null ? text.makeModelInvalid : null,
          limit: 60,
          capitalization: TextCapitalization.words,
        ),
        field(
          text.yearLabel,
          _year,
          _tidyYear == null ? text.yearInvalid('$_lastYear') : null,
          limit: 4,
          keyboardType: TextInputType.number,
        ),
        field(
          text.colourLabel,
          _colour,
          _tidyColour == null ? text.colourInvalid : null,
          limit: 30,
          capitalization: TextCapitalization.sentences,
        ),
        field(
          text.plateLabel,
          _plate,
          tidyPlate(_plate.text) == null ? text.plateInvalid : null,
          limit: 20,
          helper: draft ? null : text.plateHelper,
          action: TextInputAction.done,
        ),
      ],
    );
  }
}
