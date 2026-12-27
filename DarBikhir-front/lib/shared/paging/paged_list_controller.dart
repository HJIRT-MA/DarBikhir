import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import 'result_page.dart';

/// Loads a list page by page, and keeps it up to date after local changes.
abstract class PagedListController<T> extends ChangeNotifier {
  List<T> _items = const [];
  int _total = 0;
  int _nextPage = 0;
  int _requestId = 0;
  bool _hasMore = false;
  bool _isLoading = false;
  bool _isLoaded = false;
  bool _isDisposed = false;
  String? _errorMessage;

  List<T> get items => _items;
  int get total => _total;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoaded => _isLoaded;
  String? get errorMessage => _errorMessage;

  @protected
  Future<ResultPage<T>> fetchPage(int page);

  @protected
  String idOf(T item);

  /// Shown when the failure has no message of its own.
  @protected
  String get loadErrorMessage;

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

  void replace(T updated) =>
      replaceAll((item) => idOf(item) == idOf(updated) ? updated : item);

  @protected
  void replaceAll(T Function(T item) change) {
    _items = _items.map(change).toList(growable: false);
    _notify();
  }

  void remove(String id) {
    final remaining =
        _items.where((item) => idOf(item) != id).toList(growable: false);
    _total -= _items.length - remaining.length;
    _items = remaining;
    _notify();
  }

  Future<void> _load(int page) async {
    // A newer request (for example another filter) makes the older answers obsolete.
    final requestId = ++_requestId;
    _isLoading = true;
    _errorMessage = null;
    _notify();

    ResultPage<T>? result;
    String? error;
    try {
      result = await fetchPage(page);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = loadErrorMessage;
    }
    if (requestId != _requestId) return;

    if (result != null) {
      _items = page == 0 ? result.items : [..._items, ...result.items];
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
