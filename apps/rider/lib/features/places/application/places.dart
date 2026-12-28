import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_domain/fourb_domain.dart';

import '../../location/application/location_controller.dart';

/// The app provides it in `main`.
final rideRepositoryProvider = Provider<RideRepository>(
  (ref) => throw UnimplementedError('Override rideRepositoryProvider'),
);

final savedPlacesProvider =
    AsyncNotifierProvider.autoDispose<SavedPlacesController, List<SavedPlace>>(
      SavedPlacesController.new,
      retry: (_, _) => null,
    );

class SavedPlacesController extends AsyncNotifier<List<SavedPlace>> {
  RideRepository get _repository => ref.read(rideRepositoryProvider);

  @override
  Future<List<SavedPlace>> build() =>
      ref.watch(rideRepositoryProvider).loadSavedPlaces();

  /// Throws a [RideFailure] for the form to show.
  Future<void> save({
    required SavedPlaceKind kind,
    required Place place,
    String? id,
    String? name,
  }) => _change(
    _repository.savePlace(kind: kind, place: place, id: id, name: name),
  );

  /// Throws a [RideFailure] for the form to show.
  Future<void> delete(String id) => _change(_repository.deletePlace(id));

  Future<void> _change(Future<List<SavedPlace>> change) async {
    final List<SavedPlace> places;
    try {
      places = await change;
    } on RideFailure catch (failure) {
      // Removed on another phone.
      if (failure == RideFailure.placeNotFound && ref.mounted) {
        ref.invalidateSelf();
      }
      rethrow;
    }
    if (ref.mounted) state = AsyncData(places);
  }
}

/// Where the rider probably wants to be picked up: where the phone is, with its
/// address in the given language. Null without a precise position.
final suggestedPickupProvider = FutureProvider.autoDispose
    .family<Place?, String>((ref, languageCode) async {
      final position = ref.watch(
        locationProvider.select((location) => location.value?.position),
      );
      if (position == null || !position.isPrecise) return null;
      try {
        return await ref
            .watch(rideRepositoryProvider)
            .describe(position.point, languageCode: languageCode);
      } on RideFailure {
        // The trip can start there without an address. The server still checks
        // the area.
        return unnamedPlace(position.point);
      }
    }, retry: (_, _) => null);

/// A point whose address isn't known.
Place unnamedPlace(GeoPoint point) =>
    Place(name: '', address: '', point: point, inArea: true);
