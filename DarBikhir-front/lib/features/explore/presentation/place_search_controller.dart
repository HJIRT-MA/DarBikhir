import 'dart:async';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/errors/app_exception.dart';
import '../data/place_repository.dart';
import '../models/explore.dart';

/// Suggestions while a place is typed: the known districts at once, then the places of the server.
class PlaceSearchController extends ChangeNotifier {
  PlaceSearchController({
    required this._repository,
    required this._directory,
    required this._near,
    this.isSignedIn = true,
    this._debounce = const Duration(milliseconds: 350),
  });

  static const maxSuggestions = 8;
  static const _maxLength = 100;

  /// Longer, it is a sentence for DarAI and not a name.
  static const _maxWords = 8;

  /// From this number of words, a sentence does not wait for the places.
  static const _maxNameWords = 5;

  final PlaceRepository _repository;
  final ZoneDirectory Function() _directory;
  final LatLng Function() _near;

  /// The server only answers members; a visitor still finds the known districts.
  final bool isSignedIn;
  final Duration _debounce;

  String _text = '';
  PlaceSearchResult? _result;
  String? _errorMessage;
  bool _isLoading = false;
  bool _isDisposed = false;
  Timer? _timer;
  CancelToken? _cancelToken;
  Future<void>? _running;

  String get text => _text;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Words found nowhere; the places only match the others.
  List<String> get ignoredWords =>
      _isLoading ? const [] : _result?.ignoredWords ?? const [];

  /// False when the map service did not answer the server.
  bool get isComplete => _result?.isComplete ?? true;

  List<ExploreZone> get suggestions {
    final directory = _directory();
    final known = directory.matching(_text, limit: 3);
    final keys = known.map((zone) => zone.key).toSet();
    return [
      ...known,
      for (final place in _result?.places ?? const <ExploreZone>[])
        // The own places come with their number of offers.
        if (keys.add(place.key)) directory.byKey(place.key) ?? place,
    ].take(maxSuggestions).toList(growable: false);
  }

  bool get _isSearchable =>
      isSignedIn &&
      _text.length >= 2 &&
      _text.length <= _maxLength &&
      _text.split(' ').length <= _maxWords;

  void change(String text) {
    final trimmed = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed == _text) return;
    _text = trimmed;
    _stop();
    _errorMessage = null;
    if (_isSearchable) {
      _isLoading = true;
      _timer = Timer(_debounce, _load);
    } else {
      _isLoading = false;
      _result = null;
    }
    notifyListeners();
  }

  void retry() {
    if (!_isSearchable) return;
    _stop();
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    _load();
  }

  /// The place that has exactly the typed name, or null when it may be a sentence.
  Future<ExploreZone?> exactMatch() async {
    final wanted = ZoneDirectory.normalize(_text);
    ExploreZone? find() => suggestions
        .where(
          (zone) =>
              zone.names.contains(wanted) ||
              ZoneDirectory.normalize(zone.name) == wanted,
        )
        .firstOrNull;
    final known = find();
    if (known != null || !_isLoading) return known;
    if (_text.split(' ').length >= _maxNameWords) return null;
    if (_timer?.isActive ?? false) {
      _timer?.cancel();
      _load();
    }
    await _running;
    return _isDisposed ? null : find();
  }

  void _load() => _running = _fetch();

  Future<void> _fetch() async {
    final cancelToken = _cancelToken = CancelToken();
    PlaceSearchResult? result;
    String? error;
    try {
      result = await _repository.search(
        _text,
        near: _near(),
        cancelToken: cancelToken,
      );
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de chercher ce lieu.';
    }
    // Something else was typed meanwhile.
    if (_isDisposed || cancelToken != _cancelToken || cancelToken.isCancelled) {
      return;
    }
    _result = result;
    _errorMessage = error;
    _isLoading = false;
    notifyListeners();
  }

  void _stop() {
    _timer?.cancel();
    _cancelToken?.cancel();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stop();
    super.dispose();
  }
}
