import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_domain/fourb_domain.dart';

import '../../location/application/location_controller.dart';
import 'places.dart';

/// Null until there is enough text to search for.
final placeSearchProvider =
    NotifierProvider.autoDispose<PlaceSearch, AsyncValue<List<Place>>?>(
      PlaceSearch.new,
    );

/// Searches while someone types, with as few requests as possible.
class PlaceSearch extends Notifier<AsyncValue<List<Place>>?> {
  static const _pause = Duration(milliseconds: 400);
  static const _minLength = 3;

  final _answers = <(String, String), List<Place>>{};
  Timer? _timer;

  /// Counts the searches, so a slow answer can't replace a newer one.
  var _searches = 0;

  @override
  AsyncValue<List<Place>>? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void clear() {
    _timer?.cancel();
    _searches++;
    state = null;
  }

  void search(String text, {required String languageCode, bool now = false}) {
    _timer?.cancel();
    final search = ++_searches;
    final query = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (query.length < _minLength) {
      state = null;
      return;
    }
    if (_answers[(query, languageCode)] case final answer?) {
      state = AsyncData(answer);
      return;
    }
    state = const AsyncLoading();
    _timer = Timer(now ? Duration.zero : _pause, () async {
      final answer = await AsyncValue.guard(
        () => ref
            .read(rideRepositoryProvider)
            .search(
              query,
              languageCode: languageCode,
              near: ref.read(locationProvider).value?.position?.point,
            ),
        (error) => error is RideFailure,
      );
      if (!ref.mounted) return;
      if (answer case AsyncData(:final value)) {
        _answers[(query, languageCode)] = value;
      }
      if (search == _searches) state = answer;
    });
  }
}
