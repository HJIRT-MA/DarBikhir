import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../../listings/models/listing.dart';
import '../../listings/models/listing_filter.dart';
import '../data/ai_repository.dart';
import '../models/ai_search.dart';

class AiSearchController extends ChangeNotifier {
  AiSearchController({required this._repository});

  final AiRepository _repository;

  String _lastQuery = '';
  AiCriteria? _criteria;
  AiEngine? _engine;
  bool _fallbackUsed = false;
  List<String> _ignoredWords = const [];
  List<Listing> _items = const [];
  int _page = 0;
  int _total = 0;
  bool _hasMore = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _errorMessage;
  bool _isDisposed = false;

  String get lastQuery => _lastQuery;
  AiCriteria? get criteria => _criteria;
  AiEngine? get engine => _engine;
  bool get fallbackUsed => _fallbackUsed;
  List<String> get ignoredWords => _ignoredWords;
  List<Listing> get items => _items;
  int get total => _total;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get errorMessage => _errorMessage;
  bool get hasSearched => _criteria != null;

  Future<void> search(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.length < 2) {
      _errorMessage = 'Décrivez votre recherche en quelques mots.';
      _notify();
      return;
    }
    if (_isLoading) return;

    _lastQuery = trimmed;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    try {
      final response = await _repository.search(trimmed);
      _criteria = response.criteria;
      _engine = response.engine;
      _fallbackUsed = response.fallbackUsed;
      _ignoredWords = response.ignoredWords;
      _items = response.results.items;
      _page = response.results.page;
      _total = response.results.total;
      _hasMore = !response.results.isLast;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de lancer la recherche DarAI.';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> updateCriteria(AiCriteria updated) async {
    if (_isLoading) return;
    _criteria = updated;
    _ignoredWords = const [];
    _isLoading = true;
    _errorMessage = null;
    _notify();

    try {
      final page = await _repository.searchWithCriteria(updated);
      _items = page.items;
      _page = page.page;
      _total = page.total;
      _hasMore = !page.isLast;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de mettre à jour les résultats.';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> applyListingFilter(ListingFilter filter) =>
      updateCriteria(AiCriteria.fromListingFilter(filter));

  Future<void> loadMore() async {
    final current = _criteria;
    if (current == null || _isLoading || _isLoadingMore || !_hasMore) return;
    _isLoadingMore = true;
    _notify();

    try {
      final next = await _repository.searchWithCriteria(current, page: _page + 1);
      final known = _items.map((item) => item.id).toSet();
      _items = [
        ..._items,
        for (final item in next.items)
          if (!known.contains(item.id)) item,
      ];
      _page = next.page;
      _total = next.total;
      _hasMore = !next.isLast;
    } on AppException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Impossible de charger plus d’annonces.';
    } finally {
      _isLoadingMore = false;
      _notify();
    }
  }

  void clearError() {
    _errorMessage = null;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
