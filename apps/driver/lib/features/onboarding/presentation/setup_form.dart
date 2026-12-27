import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../application/driver_setup_controller.dart';
import 'setup_text.dart';

/// Shows [builder] once the application has loaded. The form pages open from a
/// screen that already shows it, so this only waits after a cold start.
class SetupLoaded extends ConsumerWidget {
  const SetupLoaded({required this.builder, super.key});

  final Widget Function(BuildContext context, DriverSetup setup) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(driverSetupProvider)) {
        AsyncValue(:final value?) => builder(context, value),
        _ => Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: AppLocalizations.of(context).setupLoading,
            ),
          ),
        ),
      };
}

/// What the details, vehicle and document forms share: one main button at the
/// bottom, one error line, and no way out while something is being sent.
mixin SetupForm<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  var busy = false;

  /// Whether the person already tried to send it, so errors may show.
  var tried = false;
  String? error;

  /// Runs [action], shows why it failed, and tells whether it worked.
  Future<bool> send(DriverSetup setup, Future<void> Function() action) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    DriverFailure? failure;
    try {
      await action();
    } on DriverFailure catch (thrown) {
      failure = thrown;
    }
    if (!mounted) return false;
    setState(() {
      busy = false;
      error = failure?.describe(AppLocalizations.of(context), setup);
    });
    return failure == null;
  }

  void leave() => context.canPop() ? context.pop() : context.go('/');

  Widget page({
    required String title,
    required String submitLabel,
    required VoidCallback? onSubmit,
    required List<Widget> children,
  }) {
    final text = AppLocalizations.of(context);
    return PopScope(
      canPop: !busy,
      child: FourBPage(
        title: title,
        onBack: busy ? () {} : leave,
        backTooltip: text.back,
        children: [
          ...children,
          if (error case final error?) ...[
            const SizedBox(height: FourBSpacing.s16),
            FieldMessage(error, isError: true),
          ],
          const SizedBox(height: FourBSpacing.s24),
          const Spacer(),
          FilledButton(
            onPressed: busy ? null : onSubmit,
            child: Semantics(
              liveRegion: busy,
              child: Text(busy ? text.sending : submitLabel),
            ),
          ),
        ],
      ),
    );
  }

  /// Dates here are midnight UTC. The calendar works in local time.
  Future<DateTime?> chooseDay({
    required DateTime? current,
    required DateTime first,
    required DateTime last,
    DateTime? start,
    DatePickerMode mode = DatePickerMode.day,
  }) async {
    DateTime local(DateTime day) => DateTime(day.year, day.month, day.day);
    var initial = current ?? start ?? first;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;
    final day = await showDatePicker(
      context: context,
      initialDate: local(initial),
      firstDate: local(first),
      lastDate: local(last),
      initialDatePickerMode: mode,
    );
    return day == null ? null : DateTime.utc(day.year, day.month, day.day);
  }
}

/// A bottom sheet with a title. It scrolls when the list is long.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<Widget> children,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        FourBSpacing.screenEdge,
        0,
        FourBSpacing.screenEdge,
        FourBSpacing.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: FourBSpacing.s8),
          ...children,
        ],
      ),
    ),
  ),
);
