import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_domain/fourb_domain.dart';

import '../../places/application/places.dart';

/// Where a trip starts and ends.
typedef TripEnds = ({GeoPoint pickup, GeoPoint destination});

typedef Quotes = ({FareQuotes fares, bool expired});

final quotesProvider = AsyncNotifierProvider.autoDispose
    .family<QuotesController, Quotes, TripEnds>(
      QuotesController.new,
      retry: (_, _) => null,
    );

/// Asks for the prices of one trip, and says when they no longer hold.
class QuotesController extends AsyncNotifier<Quotes> {
  QuotesController(this.ends);

  final TripEnds ends;
  DateTime? _validUntil;

  @override
  Future<Quotes> build() async {
    _validUntil = null;
    Timer? timer;
    ref.onDispose(() => timer?.cancel());
    final fares = await ref
        .watch(rideRepositoryProvider)
        .quote(pickup: ends.pickup, destination: ends.destination);
    if (ref.mounted) {
      _validUntil = clock.now().add(fares.validFor);
      timer = Timer(fares.validFor, checkExpiry);
    }
    return (fares: fares, expired: false);
  }

  /// Timers stop while the phone sleeps, so the app also asks when it wakes up.
  void checkExpiry() {
    final until = _validUntil;
    final quotes = state.value;
    if (until == null || quotes == null || clock.now().isBefore(until)) return;
    state = AsyncData((fares: quotes.fares, expired: true));
  }

  void reload() => ref.invalidateSelf();
}
