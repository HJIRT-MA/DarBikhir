import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/errors/app_exception.dart';
import '../data/location_source.dart';
import '../data/route_source.dart';
import '../models/explore.dart';
import '../models/travel_route.dart';

/// The route from the member to one place, only computed when they ask for it.
class RouteController extends ChangeNotifier {
  RouteController({required this._location, required this._source});

  final LocationSource _location;
  final RouteSource _source;

  RouteDestination? _destination;
  TravelMode _mode = TravelMode.car;
  LatLng? _origin;
  TravelRoute? _route;
  String? _errorMessage;
  bool _isLoading = false;
  bool _isDisposed = false;
  int _requestId = 0;
  CancelToken? _cancelToken;

  /// Null when no route is asked.
  RouteDestination? get destination => _destination;
  TravelMode get mode => _mode;

  /// Position of the member, to about 100 m.
  LatLng? get origin => _origin;
  TravelRoute? get route => _route;
  String? get errorMessage => _errorMessage;
  bool get isLoading => _isLoading;
  bool get isActive => _destination != null;

  Future<void> show(RouteDestination destination) {
    _destination = destination;
    // The member may have moved since the last route.
    _origin = null;
    return _load();
  }

  Future<void> changeMode(TravelMode mode) async {
    if (mode == _mode) return;
    _mode = mode;
    if (isActive) await _load();
  }

  Future<void> retry() => _load();

  void close() {
    if (!isActive) return;
    _requestId++;
    _cancelToken?.cancel();
    _destination = null;
    _origin = null;
    _route = null;
    _errorMessage = null;
    _isLoading = false;
    _notify();
  }

  Future<void> _load() async {
    final destination = _destination;
    if (destination == null) return;
    final requestId = ++_requestId;
    _cancelToken?.cancel();
    final cancelToken = _cancelToken = CancelToken();
    _route = null;
    _errorMessage = null;
    _isLoading = true;
    _notify();

    TravelRoute? route;
    String? error;
    var origin = _origin;
    try {
      origin ??= roundedPosition(await _location.currentPosition());
      if (requestId != _requestId || _isDisposed) return;
      route = await _source.fetch(
        from: origin,
        to: destination.position,
        mode: _mode,
        cancelToken: cancelToken,
      );
    } on LocationException catch (e) {
      error = e.problem == LocationProblem.denied
          ? 'Autorisez l’accès à votre position pour voir l’itinéraire.'
          : 'Votre position est introuvable. Activez la localisation.';
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de calculer l’itinéraire.';
    }
    if (requestId != _requestId || _isDisposed) return;
    _origin = origin;
    _route = route;
    _errorMessage = error;
    _isLoading = false;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelToken?.cancel();
    super.dispose();
  }
}
