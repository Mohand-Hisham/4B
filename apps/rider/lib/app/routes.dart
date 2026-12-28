import 'package:fourb_domain/fourb_domain.dart';
import 'package:go_router/go_router.dart';

import '../features/places/presentation/edit_place_page.dart';
import '../features/places/presentation/place_page.dart';
import '../features/places/presentation/place_search_page.dart';
import '../features/places/presentation/saved_places_page.dart';
import '../features/rides/application/quotes.dart';
import '../features/rides/presentation/plan_page.dart';
import '../features/rides/presentation/rides_page.dart';

/// The pages that open over the tabs. Places travel in `extra` and never in the
/// address, which can end up in a log.
final riderRoutes = [
  GoRoute(
    path: '/plan',
    builder: (_, state) => PlanPage(destination: state.extra as Place?),
  ),
  GoRoute(
    path: '/place/:role',
    redirect: (_, state) =>
        PlaceRole.values.asNameMap().containsKey(state.pathParameters['role'])
        ? null
        : '/',
    builder: (_, state) => PlacePage(
      role: PlaceRole.values.byName(state.pathParameters['role']!),
      place: state.extra as Place?,
    ),
  ),
  GoRoute(
    path: '/rides',
    redirect: (_, state) => state.extra is TripEnds ? null : '/',
    builder: (_, state) => RidesPage(ends: state.extra! as TripEnds),
  ),
  GoRoute(path: '/places', builder: (_, _) => const SavedPlacesPage()),
  GoRoute(
    path: '/places/edit',
    builder: (_, state) => EditPlacePage(saved: state.extra as SavedPlace?),
  ),
  GoRoute(path: '/places/search', builder: (_, _) => const PlaceSearchPage()),
];
