import 'explore_repository.dart';
import 'location_source.dart';
import 'place_repository.dart';
import 'recent_places.dart';
import 'route_source.dart';

/// Everything the map reads from outside, replaced together in the tests.
class ExploreSources {
  const ExploreSources({
    required this.repository,
    required this.places,
    required this.location,
    required this.recentPlaces,
    required this.routes,
  });

  final ExploreRepository repository;
  final PlaceRepository places;
  final LocationSource location;
  final RecentPlaces recentPlaces;
  final RouteSource routes;
}
