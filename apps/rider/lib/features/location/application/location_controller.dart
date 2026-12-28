import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app provides it in `main`.
final deviceLocationProvider = Provider<DeviceLocation>(
  (ref) => throw UnimplementedError('Override deviceLocationProvider'),
);

final locationProvider =
    AsyncNotifierProvider.autoDispose<LocationController, LocationState>(
      LocationController.new,
      retry: (_, _) => null,
    );

class LocationState {
  const LocationState({
    required this.access,
    required this.answered,
    this.position,
    this.finding = false,
  });

  final LocationAccess access;

  /// Whether the person already chose, so the app doesn't ask on its own again.
  final bool answered;
  final DevicePosition? position;

  /// Whether the phone is looking for its position right now.
  final bool finding;

  bool get asksFirst => !answered && access == LocationAccess.denied;

  LocationState copyWith({
    LocationAccess? access,
    bool? answered,
    DevicePosition? position,
    bool? finding,
  }) => LocationState(
    access: access ?? this.access,
    answered: answered ?? this.answered,
    position: position ?? this.position,
    finding: finding ?? this.finding,
  );
}

/// Knows whether the app may use the location, and where the phone was last.
class LocationController extends AsyncNotifier<LocationState> {
  static const _answeredKey = 'location_answered';

  /// A rider moves, so an older position is no longer where they are.
  static const _fresh = Duration(minutes: 1);

  DeviceLocation get _device => ref.read(deviceLocationProvider);
  DateTime? _foundAt;

  @override
  Future<LocationState> build() async {
    final access = await ref.watch(deviceLocationProvider).check();
    final answered =
        await SharedPreferencesAsync().getBool(_answeredKey) ?? false;
    if (access == LocationAccess.granted) {
      // The screen doesn't wait for it.
      scheduleMicrotask(() async {
        if (ref.mounted) await future;
        if (ref.mounted) await _find();
      });
    }
    return LocationState(access: access, answered: answered);
  }

  /// Asks for permission, once, from the first screen.
  Future<void> allow() async {
    final access = await _device.request();
    await _answer();
    if (!ref.mounted) return;
    _update((state) => state.copyWith(access: access, answered: true));
    if (access == LocationAccess.granted) await _find();
  }

  /// The rider types the pickup instead.
  Future<void> skip() async {
    await _answer();
    if (ref.mounted) _update((state) => state.copyWith(answered: true));
  }

  /// Finds the phone now. Asks for permission when it still can.
  Future<LocationState?> locate() async {
    final access = await _device.request();
    if (!ref.mounted) return null;
    _update((state) => state.copyWith(access: access));
    if (access == LocationAccess.granted) {
      _forget();
      await _find();
    }
    return ref.mounted ? state.value : null;
  }

  /// Looks again after a while, such as when the app comes back. Never asks.
  Future<void> refresh() async {
    await future;
    if (!ref.mounted) return;
    final access = await _device.check();
    if (!ref.mounted) return;
    _update((state) => state.copyWith(access: access));
    final foundAt = _foundAt;
    final old =
        foundAt == null || clock.now().difference(foundAt).abs() > _fresh;
    if (access != LocationAccess.granted) {
      _forget();
    } else if (old) {
      // Nothing may start from where the rider was before.
      if (_search == null) _forget();
      await _find();
    }
  }

  Future<void> openSettings() async {
    final access = state.value?.access;
    if (access != null) await _device.openSettings(access);
  }

  Future<void>? _search;

  /// Two callers share one search.
  Future<void> _find() => _search ??= () async {
    try {
      _update((state) => state.copyWith(finding: true));
      final position = await _device.current();
      if (!ref.mounted) return;
      if (position == null) {
        _forget();
      } else {
        _foundAt = clock.now();
      }
      _update((state) => state.copyWith(position: position, finding: false));
    } finally {
      _search = null;
    }
  }();

  void _forget() {
    _foundAt = null;
    _update(
      (state) => LocationState(
        access: state.access,
        answered: state.answered,
        finding: state.finding,
      ),
    );
  }

  Future<void> _answer() =>
      SharedPreferencesAsync().setBool(_answeredKey, true);

  void _update(LocationState Function(LocationState state) change) {
    if (state.value case final value?) state = AsyncData(change(value));
  }
}
