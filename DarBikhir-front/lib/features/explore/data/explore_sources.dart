import 'explore_repository.dart';
import 'location_source.dart';
import 'recent_places.dart';

/// Everything the map reads from outside, replaced together in the tests.
class ExploreSources {
  const ExploreSources({
    required this.repository,
    required this.location,
    required this.recentPlaces,
  });

  final ExploreRepository repository;
  final LocationSource location;
  final RecentPlaces recentPlaces;
}
