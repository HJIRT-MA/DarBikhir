import '../../../shared/paging/paged_list_controller.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';

/// Paged list of listings, shared by the search, the favorites and the owner space.
abstract class ListingListController extends PagedListController<Listing> {
  @override
  String idOf(Listing item) => item.id;

  @override
  String get loadErrorMessage => 'Impossible de charger les annonces.';
}

/// Lives as long as the app, so the search is kept when the user visits other tabs.
class ExploreController extends ListingListController {
  ExploreController({required this._repository});

  final ListingRepository _repository;
  ListingFilter _filter = const ListingFilter();

  ListingFilter get filter => _filter;

  Future<void> applyFilter(ListingFilter filter) {
    _filter = filter;
    return refresh();
  }

  /// The favorite marks depend on who is signed in.
  Future<void> onSessionChanged() async {
    if (isLoaded || isLoading) {
      await refresh();
    }
  }

  @override
  Future<ListingPage> fetchPage(int page) =>
      _repository.search(_filter, page: page);
}

class FavoritesController extends ListingListController {
  FavoritesController({required this._repository});

  final ListingRepository _repository;

  @override
  Future<ListingPage> fetchPage(int page) =>
      _repository.fetchFavorites(page: page);
}

class MyListingsController extends ListingListController {
  MyListingsController({required this._repository});

  final ListingRepository _repository;

  @override
  Future<ListingPage> fetchPage(int page) => _repository.fetchMine(page: page);
}
