import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_domain/fourb_domain.dart';

/// `main` provides this.
final driverRepositoryProvider = Provider<DriverRepository>(
  (ref) => throw UnimplementedError('Override driverRepositoryProvider'),
);

/// The signed-in driver's application. It is forgotten when no screen shows it,
/// so the next person on this phone never sees it.
final driverSetupProvider =
    AsyncNotifierProvider.autoDispose<DriverSetupController, DriverSetup>(
      DriverSetupController.new,
      // The person decides when to try again.
      retry: (_, _) => null,
    );

class DriverSetupController extends AsyncNotifier<DriverSetup> {
  DriverRepository get _repository => ref.read(driverRepositoryProvider);

  /// Counts the changes, so a slow load can't bring back an older state.
  var _changes = 0;

  @override
  Future<DriverSetup> build() {
    // Staff can decide while the app is in the background.
    final lifecycle = AppLifecycleListener(onResume: refresh);
    ref.onDispose(lifecycle.dispose);
    return ref.watch(driverRepositoryProvider).loadSetup();
  }

  /// Loads again in the background. A failure keeps what is on screen.
  Future<void> refresh() async {
    if (!state.hasValue) return;
    final before = _changes;
    try {
      final setup = await _repository.loadSetup();
      if (ref.mounted && _changes == before) state = AsyncData(setup);
    } on DriverFailure {
      return;
    }
  }

  // Each of these throws a [DriverFailure] for the form to show.

  Future<void> saveDetails(DriverDetails details) =>
      _change(() => _repository.saveDetails(details));

  Future<void> saveVehicle(VehicleDetails vehicle) =>
      _change(() => _repository.saveVehicle(vehicle));

  Future<void> saveDocument({
    required DocumentKind kind,
    required String frontPath,
    String? backPath,
    DateTime? date,
  }) => _change(
    () => _repository.saveDocument(
      kind: kind,
      frontPath: frontPath,
      backPath: backPath,
      date: date,
    ),
  );

  Future<void> submit() => _change(_repository.submit);

  Future<void> _change(Future<DriverSetup> Function() action) async {
    try {
      final setup = await action();
      if (!ref.mounted) return;
      _changes++;
      state = AsyncData(setup);
    } on DriverFailure catch (failure) {
      await explain(failure);
      rethrow;
    }
  }

  /// Loads whatever a [failure] says is out of date on this phone.
  Future<void> explain(DriverFailure failure) async {
    if (!ref.mounted) return;
    if (failure == DriverFailure.suspended) {
      await ref.read(accountControllerProvider.notifier).refresh();
    } else if (failure == DriverFailure.outOfDate ||
        failure == DriverFailure.setupIncomplete) {
      await refresh();
    }
  }
}
