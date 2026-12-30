import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

import '../../../core/errors/app_exception.dart';
import '../../ai/data/ai_repository.dart';
import '../../listings/models/listing.dart';
import '../../listings/models/listing_filter.dart';
import '../data/explore_sources.dart';
import '../data/location_source.dart';
import '../models/explore.dart';
import '../models/travel_route.dart';
import 'route_controller.dart';

/// Asks the screen to show the circle of [radiusKm] around [center]. A new object is a new request.
class CameraTarget {
  CameraTarget(this.center, this.radiusKm);

  final LatLng center;
  final double radiusKm;
}

/// Lives as long as the app, so the map is found again as it was left.
class ExploreMapController extends ChangeNotifier {
  ExploreMapController({
    required this._sources,
    required this._aiRepository,
  });

  static const defaultRadiusKm = 3.0;
  static const maxRecentPlaces = 5;

  /// Beyond this distance from every known place, the map stays where there are offers.
  static const _servedDistanceKm = 60;

  static const radiusChoices = [0.5, 1.0, 2.0, 3.0, 5.0, 10.0, 20.0, 50.0];

  final ExploreSources _sources;
  final AiRepository _aiRepository;

  /// Where the offers are searched. It only moves when the member chooses another place or area.
  final anchor = ValueNotifier<LatLng>(casablancaCenter);

  late final route = RouteController(
    location: _sources.location,
    source: _sources.routes,
  );

  ZoneDirectory _directory = const ZoneDirectory(casablancaZones);
  List<String> _recentKeys = const [];
  CameraTarget _cameraTarget = CameraTarget(casablancaCenter, defaultRadiusKm);
  LatLng? _userPosition;
  LocationProblem? _locationProblem;
  ExploreZone? _chosenZone;
  double _chosenRadiusKm = defaultRadiusKm;
  double? _zoneRadiusKm;
  LatLngBounds? _searchedArea;
  LatLngBounds? _shownArea;
  ListingFilter _filter = const ListingFilter();
  ExploreResult _result = const ExploreResult();
  ExplorePin? _selected;
  List<String> _ignoredWords = const [];
  String? _notice;
  String? _errorMessage;
  bool _isStarted = false;
  bool _isLoaded = false;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isLocating = false;
  bool _isPointChosen = false;
  bool _hasActed = false;
  bool _isBannerDismissed = false;
  bool _isShowingSelection = false;
  bool _isDisposed = false;
  int _page = 0;
  int _requestId = 0;
  int _session = 0;
  CancelToken? _cancelToken;

  ZoneDirectory get directory => _directory;
  CameraTarget get cameraTarget => _cameraTarget;
  LatLng? get userPosition => _userPosition;
  LocationProblem? get locationProblem => _locationProblem;
  double get radiusKm => _zoneRadiusKm ?? _chosenRadiusKm;
  ListingFilter get filter => _filter;
  ExploreResult get result => _result;
  ExplorePin? get selected => _selected;

  /// Words of the sentence that match no offer, so they were left out.
  List<String> get ignoredWords => _ignoredWords;

  /// Something to know about the zone shown, for example that no city is known around the member.
  String? get notice => _notice;
  String? get errorMessage => _errorMessage;
  bool get isLoaded => _isLoaded;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get isLocating => _isLocating;

  /// The offers come from a rectangle of the map, not from a circle.
  bool get isSearchingArea => _searchedArea != null;

  /// The member moved the map: the area shown can be searched.
  bool get canSearchShownArea => _shownArea != null;

  /// Only the listings chosen by the assistant are shown, see [showSelection].
  bool get isShowingSelection => _isShowingSelection;

  ExploreZone? get chosenZone => _chosenZone;

  /// An area has no center to show, but a chosen place keeps its pin.
  bool get isAnchorShown =>
      !isSearchingArea || _chosenZone != null || _isPointChosen;

  /// What is on the screen: the places close to it are suggested first.
  LatLng get shownCenter =>
      _shownArea?.center ?? _searchedArea?.center ?? anchor.value;

  /// Where the map is found again after another screen.
  CameraTarget get lastTarget {
    final area = _searchedArea;
    if (area == null) return CameraTarget(anchor.value, radiusKm);
    const distance = Distance();
    final width = distance(area.northWest, area.northEast);
    final height = distance(area.northWest, area.southWest);
    // All the prices of a selection, even far from each other in one direction only.
    final side = _isShowingSelection
        ? math.max(width, height)
        : math.min(width, height);
    return CameraTarget(area.center, side / 2200);
  }

  bool get isBannerDismissed => _isBannerDismissed;

  void dismissBanner() {
    _isBannerDismissed = true;
    _notify();
  }

  String get zoneName => _isShowingSelection
      ? 'Choix de l’assistant'
      : isSearchingArea
      ? 'Zone affichée'
      : _chosenZone?.name ?? _result.zoneName ?? 'Autour de ce point';

  /// Distance between the member and the pin, or null when it means nothing.
  double? get metersFromUser {
    final user = _userPosition;
    if (user == null) return null;
    final meters = const Distance().as(LengthUnit.Meter, user, anchor.value);
    return meters < 50 ? null : meters;
  }

  List<ExploreZone> get recentZones => _recentKeys
      .map((key) => _directory.byKey(key) ?? ExploreZone.fromKey(key))
      .nonNulls
      .toList(growable: false);

  /// Other places to try: the landmarks of Casablanca, or the districts with most offers of another city.
  List<ExploreZone> get suggestedZones {
    final recent = _recentKeys.toSet();
    final city = _directory.closestTo(anchor.value)?.city;
    final Iterable<ExploreZone> candidates;
    if (city == null || city == 'Casablanca') {
      candidates = casablancaZones
          .map((zone) => _directory.byKey(zone.key) ?? zone);
    } else {
      candidates = _directory.zones
          .where((zone) => zone.city == city && zone.kind == ZoneKind.district)
          .toList()
        ..sort((a, b) => (b.listings ?? 0).compareTo(a.listings ?? 0));
    }
    return candidates
        .where((zone) => !recent.contains(zone.key))
        .take(6)
        .toList(growable: false);
  }

  // --- Life cycle ---

  /// Shows Casablanca at once, then moves to the member if they accept: the map never waits for a permission.
  Future<void> start() async {
    if (_isStarted) return;
    _isStarted = true;
    await Future.wait([
      _loadPlaces(),
      refresh(),
      _locate(isAsked: false),
    ]);
  }

  /// A signed-in member leaves nothing behind on the device: filters, selection, position and places.
  Future<void> onSessionChanged({required bool wasSignedIn}) async {
    if (!wasSignedIn) {
      // The hearts depend on who is signed in.
      if (_isStarted) await refresh();
      return;
    }
    _session++;
    _requestId++;
    _cancelToken?.cancel();
    route.close();
    anchor.value = casablancaCenter;
    _cameraTarget = CameraTarget(casablancaCenter, defaultRadiusKm);
    _userPosition = null;
    _locationProblem = null;
    _chosenZone = null;
    _chosenRadiusKm = defaultRadiusKm;
    _zoneRadiusKm = null;
    _searchedArea = null;
    _shownArea = null;
    _isPointChosen = false;
    _filter = const ListingFilter();
    _result = const ExploreResult();
    _selected = null;
    _ignoredWords = const [];
    _notice = null;
    _errorMessage = null;
    _recentKeys = const [];
    _isLoaded = false;
    _isLoading = false;
    _isLoadingMore = false;
    _isLocating = false;
    _hasActed = false;
    _isBannerDismissed = false;
    _isShowingSelection = false;
    final wasStarted = _isStarted;
    _isStarted = false;
    _notify();
    try {
      await _sources.recentPlaces.write(const []);
    } catch (_) {
      // Nothing was stored.
    }
    if (wasStarted && hasListeners) {
      await start();
    }
  }

  Future<void> _loadPlaces() async {
    final session = _session;
    try {
      final recent = await _sources.recentPlaces.read();
      if (session == _session && _recentKeys.isEmpty) _recentKeys = recent;
    } catch (_) {
      // The suggestions are enough.
    }
    try {
      final zones = await _sources.repository.fetchZones();
      if (zones.isNotEmpty) _directory = ZoneDirectory(zones);
    } catch (_) {
      // The places of Casablanca stay available.
    }
    _notify();
  }

  // --- Position ---

  /// The button on the map: the member asks for it, so the map always moves.
  Future<void> recenter() => _locate(isAsked: true);

  Future<void> _locate({required bool isAsked}) async {
    if (_isLocating) return;
    final session = _session;
    _isLocating = true;
    _notify();
    LatLng? position;
    LocationProblem? problem;
    try {
      position = await _sources.location.currentPosition();
    } on LocationException catch (e) {
      problem = e.problem;
    } catch (_) {
      problem = LocationProblem.unavailable;
    }
    if (session != _session || _isDisposed) return;
    _isLocating = false;
    _locationProblem = problem;
    if (position == null) {
      _notify();
      return;
    }
    _userPosition = position;
    if (!isAsked && _hasActed) {
      // The member already chose another place while the browser was asking.
      _notify();
      return;
    }
    final closest = _directory.closestTo(position);
    final isServed = closest == null ||
        const Distance().as(LengthUnit.Kilometer, closest.center, position) <=
            _servedDistanceKm;
    if (!isServed && !isAsked) {
      _notice = 'Aucune ville connue autour de vous : voici Casablanca.';
      _notify();
      return;
    }
    await _goTo(roundedPosition(position));
  }

  // --- Moves of the map ---

  /// Called while the member moves or zooms the map: the offers and the pin stay where they are.
  void onMapMoved(LatLngBounds shownArea) {
    final wasShown = _shownArea != null;
    _hasActed = true;
    _shownArea = shownArea;
    if (!wasShown) _notify();
  }

  /// "Rechercher dans cette zone": the whole visible part of the map.
  Future<void> searchShownArea() {
    final area = _shownArea;
    if (area == null) return Future.value();
    route.close();
    if (!area.contains(anchor.value) ||
        (_chosenZone == null && !_isPointChosen)) {
      anchor.value = area.center;
      _chosenZone = null;
      _isPointChosen = false;
    }
    _searchedArea = area;
    _shownArea = null;
    _selected = null;
    _notice = null;
    return _load();
  }

  /// A long press puts the pin anywhere.
  Future<void> choosePoint(LatLng point) {
    _hasActed = true;
    route.close();
    _placeAnchor(roundedPosition(point), null);
    _isPointChosen = true;
    return _load();
  }

  Future<void> chooseZone(ExploreZone zone) {
    _hasActed = true;
    route.close();
    _remember(zone);
    return _goTo(zone.center, zone: zone);
  }

  Future<void> _goTo(LatLng position, {ExploreZone? zone}) {
    _placeAnchor(position, zone);
    return _load();
  }

  void _placeAnchor(LatLng position, ExploreZone? zone) {
    anchor.value = position;
    _chosenZone = zone;
    _isPointChosen = false;
    _zoneRadiusKm = zone?.suggestedRadiusKm;
    _searchedArea = null;
    _shownArea = null;
    _selected = null;
    _notice = null;
    _cameraTarget = CameraTarget(position, radiusKm);
  }

  void _remember(ExploreZone zone) {
    _recentKeys = [
      zone.key,
      ..._recentKeys.where((key) => key != zone.key),
    ].take(maxRecentPlaces).toList(growable: false);
    unawaited(
      _sources.recentPlaces.write(_recentKeys).catchError((Object _) {}),
    );
  }

  // --- Criteria ---

  Future<void> applyFilter(ListingFilter filter) {
    _hasActed = true;
    _filter = filter;
    _ignoredWords = const [];
    _selected = null;
    return _load();
  }

  /// The form: a place (or the current one), a budget and a radius.
  Future<void> search({
    ExploreZone? zone,
    required ListingFilter filter,
    required double radiusKm,
  }) {
    _hasActed = true;
    route.close();
    _filter = filter;
    _ignoredWords = const [];
    _chosenRadiusKm = radiusKm;
    if (zone != null) _remember(zone);
    _placeAnchor(zone?.center ?? anchor.value, zone ?? _chosenZone);
    // The radius chosen in the form is stronger than the one of the city.
    _zoneRadiusKm = null;
    _cameraTarget = CameraTarget(anchor.value, radiusKm);
    return _load();
  }

  Future<void> widenZone() =>
      changeRadius((radiusKm * 2).clamp(1, 50).toDouble());

  /// The same place and criteria, closer or further.
  Future<void> changeRadius(double radiusKm) {
    final isPointChosen = _isPointChosen;
    final done = search(filter: _filter, radiusKm: radiusKm);
    _isPointChosen = isPointChosen;
    return done;
  }

  double? get smallerRadiusKm =>
      radiusChoices.where((choice) => choice < radiusKm).lastOrNull;
  double? get largerRadiusKm =>
      radiusChoices.where((choice) => choice > radiusKm).firstOrNull;

  Future<void> clearCriteria() => applyFilter(const ListingFilter());

  /// Lets DarAI understand the sentence, then shows its criteria on the map.
  /// Returns null on success, or the reason of the failure.
  ///
  /// The amounts typed next to the sentence are used when it has none.
  Future<String?> askDarAi(
    String sentence, {
    int? minPrice,
    int? maxPrice,
  }) async {
    final session = _session;
    final trimmed = sentence.trim();
    if (trimmed.length < 2) {
      return 'Décrivez votre recherche en quelques mots.';
    }
    try {
      final answer = await _aiRepository.search(trimmed);
      if (session != _session) return null;
      final criteria = answer.criteria;

      // The place moves the map instead of filtering the text, so the close offers appear too.
      // Only the words left by DarAI count: "salam" or "riad" may also be a district.
      final textWords = {
        ...ZoneDirectory.normalize(criteria.q ?? '').split(' '),
        ...answer.ignoredWords.map(ZoneDirectory.normalize),
      }..remove('');
      final place = _directory.extract(
        textWords.join(' '),
        city: criteria.city,
        around: anchor.value,
      );
      final remaining = place.rest.split(' ').where((word) => word.isNotEmpty);
      final ignored = answer.ignoredWords.map(ZoneDirectory.normalize).toSet();

      final hasPrice = criteria.minPrice != null || criteria.maxPrice != null;

      _hasActed = true;
      route.close();
      _ignoredWords = remaining.where(ignored.contains).toList();
      _filter = _withPlaceOnMap(
        criteria.toListingFilter(),
        remaining.where((word) => !ignored.contains(word)).join(' '),
        // A city that is not on the map stays a criterion.
        city: place.zone == null ? criteria.city : null,
        minPrice: hasPrice ? criteria.minPrice : minPrice,
        maxPrice: hasPrice ? criteria.maxPrice : maxPrice,
      );
      final zone = place.zone;
      if (zone != null) _remember(zone);
      _placeAnchor(zone?.center ?? anchor.value, zone ?? _chosenZone);
      await _load();

      if (_filter.query.isNotEmpty &&
          _errorMessage == null &&
          _result.primary.isEmpty &&
          _result.nearby.isEmpty) {
        _ignoredWords = [..._ignoredWords, ..._filter.query.split(' ')];
        _filter = _filter.withQuery('');
        await _load();
      }
      if (session == _session &&
          zone == null &&
          _errorMessage == null &&
          _filter.isEmpty &&
          _ignoredWords.isNotEmpty) {
        // Nothing was understood: the same offers without a word would look like an answer.
        _notice = 'Aucun lieu connu ni aucune offre pour '
            '« ${_ignoredWords.join(' ')} ». La carte n’a pas bougé.';
        _ignoredWords = const [];
        _notify();
      }
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Impossible de lancer la recherche DarAI.';
    }
  }

  static ListingFilter _withPlaceOnMap(
    ListingFilter filter,
    String query, {
    required String? city,
    required int? minPrice,
    required int? maxPrice,
  }) =>
      ListingFilter(
        query: query,
        city: city ?? '',
        propertyType: filter.propertyType,
        minPrice: minPrice,
        maxPrice: maxPrice,
        rentalType: filter.rentalType,
        minBedrooms: filter.minBedrooms,
        furnished: filter.furnished,
        availableOn: filter.availableOn,
        features: filter.features,
      );

  // --- Route ---

  /// Only for a place that was chosen: not a whole screen, nor where the member already is.
  bool get canShowRouteToZone =>
      (_chosenZone != null || _isPointChosen) &&
      (_userPosition == null || metersFromUser != null);

  Future<void> showRouteToZone() => route.show(
        RouteDestination(
          name: _chosenZone?.name ?? _result.zoneName ?? 'ce point',
          position: anchor.value,
        ),
      );

  Future<void> showRouteToOffer(ExplorePin pin) => route.show(
        RouteDestination(
          name: pin.title,
          position: pin.position,
          isOnlyCity: !pin.isDistrictKnown,
        ),
      );

  // --- Pins ---

  void select(ExplorePin? pin) {
    if (pin != null) {
      _hasActed = true;
      route.close();
    }
    _selected = pin;
    _notify();
  }

  void showFavorite(String listingId, {required bool isFavorite}) {
    ExplorePin change(ExplorePin pin) =>
        pin.id == listingId ? pin.withFavorite(isFavorite) : pin;
    _result = _result.mapPins(change);
    final selected = _selected;
    if (selected != null) _selected = change(selected);
    _notify();
  }

  // --- Loading ---

  /// Exactly these listings, without the others around, until the member searches something else.
  void showSelection(List<ExplorePin> pins) {
    if (pins.isEmpty) return;
    _requestId++;
    _cancelToken?.cancel();
    _hasActed = true;
    route.close();
    // Wider than the listings, so that no price is cut by the edge of the screen.
    final points = pins.map((pin) => pin.position);
    final bounds = LatLngBounds.fromPoints(points.toList());
    final height = math.max((bounds.north - bounds.south) * 0.25, 0.004);
    final width = math.max((bounds.east - bounds.west) * 0.25, 0.005);
    final area = LatLngBounds.unsafe(
      north: bounds.north + height,
      south: bounds.south - height,
      east: bounds.east + width,
      west: bounds.west - width,
    );
    _placeAnchor(area.center, null);
    _searchedArea = area;
    _filter = const ListingFilter();
    _ignoredWords = const [];
    _errorMessage = null;
    _result = ExploreResult(primary: pins, totalInZone: pins.length);
    _isShowingSelection = true;
    _isLoaded = true;
    _isLoading = false;
    _isLoadingMore = false;
    _cameraTarget = lastTarget;
    _notify();
  }

  /// Every listing of the area where the selection is.
  Future<void> showAllOffers() => _load();

  /// The same search again. A selection has nothing to search.
  Future<void> refresh() => _isShowingSelection ? Future.value() : _load();

  Future<void> _load() async {
    final requestId = ++_requestId;
    _isShowingSelection = false;
    // The older answer would put its pins in the wrong place.
    _cancelToken?.cancel();
    final cancelToken = _cancelToken = CancelToken();
    _isLoading = true;
    _isLoadingMore = false;
    _errorMessage = null;
    _notify();

    ExploreResult? result;
    String? error;
    try {
      result = await _fetch(0, cancelToken);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger les offres.';
    }
    if (requestId != _requestId || _isDisposed) return;

    if (result != null) {
      _result = result;
      _page = 0;
      _isLoaded = true;
      final selectedId = _selected?.id;
      if (selectedId != null) {
        _selected = [...result.primary, ...result.nearby]
                .where((pin) => pin.id == selectedId)
                .firstOrNull ??
            _selected;
      }
    }
    // After a failure, the pins already shown stay on the map.
    _errorMessage = error;
    _isLoading = false;
    _notify();
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_result.hasMore) return;
    final requestId = _requestId;
    _isLoadingMore = true;
    _notify();
    ExploreResult? next;
    String? error;
    try {
      next = await _fetch(_page + 1, _cancelToken);
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Impossible de charger les offres.';
    }
    if (requestId != _requestId || _isDisposed) return;
    if (next != null) {
      _result = _result.withMore(next);
      _page++;
    }
    _errorMessage = error;
    _isLoadingMore = false;
    _notify();
  }

  Future<ExploreResult> _fetch(int page, CancelToken? cancelToken) =>
      _sources.repository.explore(
        anchor: anchor.value,
        radiusKm: radiusKm,
        visibleArea: _searchedArea,
        filter: _filter,
        page: page,
        cancelToken: cancelToken,
      );

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _cancelToken?.cancel();
    route.dispose();
    anchor.dispose();
    super.dispose();
  }
}

/// Labels of the active criteria, with what the filter becomes without each of them.
List<({String label, ListingFilter without})> activeCriteria(
  ListingFilter filter,
) {
  ListingFilter copy({
    bool query = true,
    bool city = true,
    bool propertyType = true,
    bool price = true,
    bool rentalType = true,
    bool bedrooms = true,
    bool furnished = true,
    bool date = true,
    ListingFeature? withoutFeature,
  }) =>
      ListingFilter(
        query: query ? filter.query : '',
        city: city ? filter.city : '',
        propertyType: propertyType ? filter.propertyType : null,
        minPrice: price ? filter.minPrice : null,
        maxPrice: price ? filter.maxPrice : null,
        rentalType: rentalType ? filter.rentalType : null,
        minBedrooms: bedrooms ? filter.minBedrooms : null,
        furnished: furnished ? filter.furnished : null,
        availableOn: date ? filter.availableOn : null,
        features: {...filter.features}..remove(withoutFeature),
      );

  final min = filter.minPrice?.toDouble();
  final max = filter.maxPrice?.toDouble();
  return [
    if (filter.query.isNotEmpty)
      (label: '« ${filter.query} »', without: copy(query: false)),
    if (filter.city.isNotEmpty)
      (label: filter.city, without: copy(city: false)),
    if (filter.rentalType != null)
      (label: filter.rentalType!.label, without: copy(rentalType: false)),
    if (filter.propertyType != null)
      (label: filter.propertyType!.label, without: copy(propertyType: false)),
    if (min != null || max != null)
      (
        label: min == null
            ? 'Max ${formatPrice(max!)}'
            : max == null
                ? 'Min ${formatPrice(min)}'
                : '${formatPrice(min)} à ${formatPrice(max)}',
        without: copy(price: false),
      ),
    if (filter.minBedrooms != null)
      (
        label: '${filter.minBedrooms} ch. ou plus',
        without: copy(bedrooms: false),
      ),
    if (filter.furnished != null)
      (
        label: filter.furnished! ? 'Meublé' : 'Non meublé',
        without: copy(furnished: false),
      ),
    if (filter.availableOn != null)
      (
        label: 'Libre le ${formatDate(filter.availableOn!)}',
        without: copy(date: false),
      ),
    for (final feature in filter.features)
      (label: feature.label, without: copy(withoutFeature: feature)),
  ];
}
