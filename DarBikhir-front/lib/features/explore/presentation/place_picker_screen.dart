import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/map_config.dart';
import '../data/explore_sources.dart';
import '../data/location_source.dart';
import '../models/explore.dart';
import 'explore_theme.dart';
import 'place_search_controller.dart';
import 'widgets/map_buttons.dart';
import 'widgets/place_suggestions.dart';

/// Lets an owner choose a place. Returns null when they go back without choosing.
typedef PlacePicker = Future<ChosenPlace?> Function(
  BuildContext context, {
  LatLng? current,
  required String city,
  required String district,
});

/// The map moves under a fixed pin; "Choisir ce lieu" returns a [ChosenPlace].
class PlacePickerScreen extends StatefulWidget {
  const PlacePickerScreen({
    super.key,
    required this.sources,
    this.current,
    this.city = '',
    this.district = '',
  });

  final ExploreSources sources;

  /// The place chosen before.
  final LatLng? current;

  /// Already typed in the form: the map opens there.
  final String city;
  final String district;

  @override
  State<PlacePickerScreen> createState() => _PlacePickerScreenState();
}

class _PlacePickerScreenState extends State<PlacePickerScreen> {
  static const _streetZoom = 16.0;
  static const _pinSize = 48.0;

  final _mapController = MapController();
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  ZoneDirectory _directory = const ZoneDirectory(casablancaZones);
  late final ValueNotifier<LatLng> _center;
  late double _initialZoom;
  late final _places = PlaceSearchController(
    repository: widget.sources.places,
    directory: () => _directory,
    near: () => _center.value,
  );

  /// The place shown at first is only a suggestion: the owner must choose.
  late bool _hasChosen = widget.current != null;
  bool _isMapReady = false;
  bool _isLocating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final start = _startingPoint();
    _center = ValueNotifier(start.position);
    _initialZoom = start.zoom;
    _loadPlaces();
  }

  @override
  void dispose() {
    _mapController.dispose();
    _places.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    _center.dispose();
    super.dispose();
  }

  ({LatLng position, double zoom}) _startingPoint() {
    final current = widget.current;
    if (current != null) return (position: current, zoom: _streetZoom);
    final typed = _directory.locate(widget.city, widget.district);
    if (typed == null) return (position: casablancaCenter, zoom: 12);
    return (position: typed.center, zoom: _zoomFor(typed));
  }

  static double _zoomFor(ExploreZone zone) =>
      zone.type == PlaceType.city
          ? 13
          : zone.type == PlaceType.district
              ? 15
              : _streetZoom;

  Future<void> _loadPlaces() async {
    try {
      final zones = await widget.sources.repository.fetchZones();
      if (!mounted || zones.isEmpty) return;
      setState(() => _directory = ZoneDirectory(zones));
      if (!_hasChosen) {
        final start = _startingPoint();
        _initialZoom = start.zoom;
        _moveTo(start.position, start.zoom);
      }
    } catch (_) {
      // The places of Casablanca stay available, and the map can be moved.
    }
  }

  void _moveTo(LatLng position, double zoom) {
    _center.value = position;
    if (_isMapReady) _mapController.move(position, zoom);
  }

  void _choose(LatLng position, double zoom) {
    _moveTo(position, zoom);
    setState(() {
      _hasChosen = true;
      _error = null;
    });
  }

  void _chooseZone(ExploreZone zone) {
    _searchController.clear();
    _places.change('');
    _searchFocus.unfocus();
    _choose(zone.center, _zoomFor(zone));
  }

  Future<void> _locate() async {
    setState(() {
      _isLocating = true;
      _error = null;
    });
    LatLng? position;
    String? error;
    try {
      position = await widget.sources.location.currentPosition();
    } on LocationException catch (e) {
      error = e.problem == LocationProblem.denied
          ? 'Position refusée : déplacez la carte ou cherchez un quartier.'
          : 'Position introuvable : déplacez la carte ou cherchez un quartier.';
    }
    if (!mounted) return;
    setState(() {
      _isLocating = false;
      _error = error;
    });
    if (position != null) _choose(position, 17);
  }

  void _confirm() => Navigator.of(context).pop(
        ChosenPlace(_center.value, _directory.around(_center.value)),
      );

  @override
  Widget build(BuildContext context) => Theme(
        data: exploreTheme(),
        child: Scaffold(
          appBar: AppBar(title: const Text('Emplacement du logement')),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([_searchController, _searchFocus]),
              builder: (context, _) => Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      textInputAction: TextInputAction.search,
                      onChanged: _places.change,
                      onSubmitted: (_) {
                        final zone = _places.suggestions.firstOrNull;
                        if (zone != null) _chooseZone(zone);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Chercher un quartier, une rue, une école…',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: _buildMap()),
                        if (_searchController.text.trim().isNotEmpty)
                          Positioned.fill(child: _buildSuggestions()),
                      ],
                    ),
                  ),
                  // The keyboard needs the room.
                  if (!_searchFocus.hasFocus) _buildConfirmation(),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _buildMap() => Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center.value,
              initialZoom: _initialZoom,
              minZoom: MapConfig.minZoom,
              maxZoom: MapConfig.maxZoom,
              backgroundColor: MapConfig.background,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () => _isMapReady = true,
              onTap: (_, point) =>
                  _choose(point, _mapController.camera.zoom),
              onPositionChanged: (camera, hasGesture) {
                if (!hasGesture) return;
                _center.value = camera.center;
                if (!_hasChosen) setState(() => _hasChosen = true);
              },
            ),
            children: [Builder(builder: MapConfig.tileLayer)],
          ),
          IgnorePointer(
            child: Center(
              child: Transform.translate(
                // The tip of the pin is on the center of the map.
                offset: const Offset(0, 4 - _pinSize / 2),
                child: const Icon(
                  Icons.location_on,
                  size: _pinSize,
                  color: ExploreColors.accentStrong,
                  shadows: [Shadow(color: Colors.black38, blurRadius: 8)],
                ),
              ),
            ),
          ),
          const Positioned(left: 8, bottom: 8, child: MapCredits()),
          Positioned(
            right: 14,
            bottom: 14,
            child: MapCircleButton(
              icon: Icons.my_location_rounded,
              tooltip: 'Utiliser ma position',
              isBusy: _isLocating,
              onPressed: _locate,
            ),
          ),
        ],
      );

  Widget _buildSuggestions() => Material(
        color: ExploreColors.background,
        child: SingleChildScrollView(
          child: PlaceSuggestions(controller: _places, onChoose: _chooseZone),
        ),
      );

  Widget _buildConfirmation() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ValueListenableBuilder(
              valueListenable: _center,
              builder: (context, center, _) => Text(
                _hasChosen
                    ? placeLabel(_directory.around(center))
                    : 'Déplacez la carte jusqu’au logement',
                style: const TextStyle(
                  color: ExploreColors.text,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _error ??
                  'Les autres membres voient ce lieu à environ 100 m près, '
                      'jamais l’adresse exacte.',
              style: TextStyle(
                color: _error == null
                    ? ExploreColors.mutedText
                    : ExploreColors.alert,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: _hasChosen ? _confirm : null,
              child: const Text('Choisir ce lieu'),
            ),
          ],
        ),
      );
}
