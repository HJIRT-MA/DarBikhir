import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../data/listing_repository.dart';
import '../models/listing.dart';
import '../models/listing_filter.dart';

/// Paged list of listings, shared by the search, the favorites and the owner space.
abstract class ListingListController extends ChangeNotifier {
  List<Listing> _listings = const [];
  int _total = 0;
  int _nextPage = 0;
  int _requestId = 0;
  bool _hasMore = false;
  bool _isLoading = false;
  bool _isLoaded = false;
  bool _isDisposed = false;
  String? _errorMessage;

  List<Listing> get listings => _listings;
  int get total => _total;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  String? get errorMessage => _errorMessage;

  @protected
  Future<ListingPage> fetchPage(int page);

  Future<void> ensureLoaded() async {
    if (!_isLoaded && !_isLoading) {
      await refresh();
    }
  }

  Future<void> refresh() => _load(0);

  Future<void> loadMore() async {
    if (_hasMore && !_isLoading) {
      await _load(_nextPage);
    }
  }

  /// Forces a reload the next time a screen calls [ensureLoaded].
  void markStale() => _isLoaded = false;

  void replace(Listing updated) {
    _listings = [
      for (final listing in _listings)
        listing.id == updated.id ? updated : listing,
    ];
    _notify();
  }

  void remove(String listingId) {
    final remaining = _listings
        .where((listing) => listing.id != listingId)
        .toList(growable: false);
    _total -= _listings.length - remaining.length;
    _listings = remaining;
    _notify();
  }

  Future<void> _load(int page) async {
    // A newer request (for example another filter) makes the older answers obsolete.
    final requestId = ++_requestId;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    ListingPage? result;
    String? error;
    try {
      result = await fetchPage(page);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger les annonces.';
    }
    if (requestId != _requestId) return;

    if (result != null) {
      _listings =
          page == 0 ? result.listings : [..._listings, ...result.listings];
      _total = result.total;
      _hasMore = !result.isLast;
      _nextPage = result.page + 1;
      _isLoaded = true;
    }
    _errorMessage = error;
    _isLoading = false;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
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
