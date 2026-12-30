import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/router.dart';
import '../../../core/config/map_config.dart';
import '../../assistant/presentation/assistant_button.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../notifications/presentation/notification_controllers.dart';
import '../data/place_repository.dart';
import '../models/explore.dart';
import '../models/travel_route.dart';
import 'explore_actions.dart';
import 'explore_map_controller.dart';
import 'explore_theme.dart';
import 'route_controller.dart';
import 'widgets/anchor_pin.dart';
import 'widgets/dar_ai_banner.dart';
import 'widgets/explore_drawer.dart';
import 'widgets/explore_search_sheet.dart';
import 'widgets/explore_sheet.dart';
import 'widgets/map_buttons.dart';
import 'widgets/pin_preview_card.dart';
import 'widgets/place_suggestions.dart' show placeIcon;
import 'widgets/price_marker.dart';
import 'widgets/route_panel.dart';

/// First screen of the app: the offers on a map, with a sheet to search and compare.
class ExploreMapScreen extends StatefulWidget {
  const ExploreMapScreen({
    super.key,
    required this.controller,
    required this.actions,
    required this.places,
    required this.authController,
    required this.unreadController,
  });

  final ExploreMapController controller;
  final ExploreActions actions;
  final PlaceRepository places;
  final AuthController authController;
  final UnreadCountController unreadController;

  @override
  State<ExploreMapScreen> createState() => _ExploreMapScreenState();
}

class _ExploreMapScreenState extends State<ExploreMapScreen>
    with SingleTickerProviderStateMixin {
  static const _peek = 0.22;
  static const _half = 0.48;
  static const _full = 0.9;

  /// Above this height, the sheet covers the floating elements: they disappear.
  static const _floatingLimit = 0.62;

  /// The sheet stays readable on a computer.
  static const _maxPanelWidth = 560.0;

  /// From this width, the sheet becomes a panel on the left of the map.
  static const _wideLayout = 900.0;
  static const _sidePanelWidth = 400.0;

  /// Offer preview or route panel.
  static const _previewHeight = 246.0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _mapController = MapController();
  final _sheetController = DraggableScrollableController();
  final _sheetExtent = ValueNotifier<double>(_half);
  final _panelScroll = ScrollController();
  late final _cameraAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  /// Without the side panel.
  Size _mapSize = Size.zero;
  bool _isWide = false;
  bool _isMenuOpen = false;
  bool _isMapReady = false;
  VoidCallback? _cameraStep;
  late CameraTarget _shownTarget = widget.controller.cameraTarget;

  TravelRoute? _shownRoute;
  bool _isRouteOpen = false;

  ExploreResult? _markersResult;
  String? _markersSelectedId;
  List<Marker> _markers = const [];

  ExploreMapController get _controller => widget.controller;
  RouteController get _route => widget.controller.route;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    _route.addListener(_onRouteChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.start());
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _route.removeListener(_onRouteChanged);
    _cameraAnimation.dispose();
    _mapController.dispose();
    _sheetController.dispose();
    _sheetExtent.dispose();
    _panelScroll.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final target = _controller.cameraTarget;
    if (!identical(target, _shownTarget)) {
      _shownTarget = target;
      _showTarget(target);
    }
  }

  void _onRouteChanged() {
    if (_route.isActive != _isRouteOpen) {
      _isRouteOpen = _route.isActive;
      // The map needs the room; the preview behind the route does too.
      _moveSheet(
        _isRouteOpen || _controller.selected != null ? _peek : _half,
      );
    }
    final route = _route.route;
    if (!identical(route, _shownRoute)) {
      _shownRoute = route;
      if (route != null) _showRoute(route);
    }
  }

  // --- Camera ---

  /// Shows the whole route between the top buttons and the panel.
  void _showRoute(TravelRoute route) {
    if (!_isMapReady || _mapSize.isEmpty || route.points.isEmpty) return;
    final top = _mapSize.height * 0.14;
    final bottom = _isWide
        ? 60.0
        : math.min(
            _mapSize.height * _peek + _previewHeight + 20,
            _mapSize.height * 0.66,
          );
    final fitted = CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(route.points),
      padding: EdgeInsets.fromLTRB(44, top, 44, bottom),
      maxZoom: 16,
    ).fit(_mapController.camera);
    _moveCamera(
      fitted.center,
      fitted.zoom,
      Offset(_mapSize.width / 2, _mapSize.height / 2),
    );
  }

  /// The pin stays in the part of the map that the sheet and the banner do not cover.
  Offset get _focus => Offset(_mapSize.width / 2, _freeHeight * 0.55);

  /// Height of the map that nothing covers.
  double get _freeHeight => _mapSize.height * (_isWide ? 1 : 1 - _half);

  double _zoomFor(CameraTarget target) {
    final pixels = math.min(_mapSize.width, _freeHeight);
    if (pixels <= 0) return 13;
    final metersPerPixel = 2.2 * target.radiusKm * 1000 / pixels;
    final zoom = math.log(
          156543 *
              math.cos(target.center.latitude * math.pi / 180) /
              metersPerPixel,
        ) /
        math.ln2;
    // The images are only sharp at a whole zoom; the edge of the circle may be cut a little.
    return (zoom + 0.35)
        .floorToDouble()
        .clamp(MapConfig.minZoom, 16)
        .toDouble();
  }

  void _showTarget(CameraTarget target, {bool isAnimated = true}) =>
      _moveCamera(target.center, _zoomFor(target), _focus, isAnimated);

  /// Moves the map until [point] is under [place], a position on the screen.
  void _moveCamera(
    LatLng point,
    double zoom,
    Offset place, [
    bool isAnimated = true,
  ]) {
    if (!_isMapReady || _mapSize.isEmpty) return;
    final offset = place - Offset(_mapSize.width / 2, _mapSize.height / 2);
    _stopCamera();
    if (!isAnimated || MediaQuery.disableAnimationsOf(context)) {
      _mapController.move(point, zoom, offset: offset);
      return;
    }
    final camera = _mapController.camera;
    final from = camera.screenOffsetToLatLng(place);
    final fromZoom = camera.zoom;
    void step() {
      final t = Curves.easeInOutCubic.transform(_cameraAnimation.value);
      _mapController.move(
        LatLng(
          from.latitude + (point.latitude - from.latitude) * t,
          from.longitude + (point.longitude - from.longitude) * t,
        ),
        fromZoom + (zoom - fromZoom) * t,
        offset: offset,
      );
    }

    _cameraStep = step;
    _cameraAnimation
      ..addListener(step)
      ..forward(from: 0);
  }

  void _stopCamera() {
    final step = _cameraStep;
    if (step != null) _cameraAnimation.removeListener(step);
    _cameraStep = null;
    _cameraAnimation.stop();
  }

  void _onMapEvent(MapEvent event) {
    if (event is! MapEventWithMove) return;
    switch (event.source) {
      case MapEventSource.mapController ||
            MapEventSource.nonRotatedSizeChange ||
            MapEventSource.fitCamera ||
            MapEventSource.custom:
        // Moved by the app itself, not by the member.
        return;
      case _:
        _stopCamera();
        _controller.onMapMoved(_visibleArea(event.camera));
    }
  }

  LatLngBounds _visibleArea(MapCamera camera) => LatLngBounds(
        camera.screenOffsetToLatLng(Offset.zero),
        camera.screenOffsetToLatLng(
          Offset(_mapSize.width, _freeHeight),
        ),
      );

  // --- Actions ---

  Future<void> _moveSheet(double extent) async {
    if (!_sheetController.isAttached) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheetController.jumpTo(extent);
      return;
    }
    await _sheetController.animateTo(
      extent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  void _onHandleTap() {
    final extent = _sheetExtent.value;
    _moveSheet(extent < _half - 0.05
        ? _half
        : extent < _full - 0.05
            ? _full
            : _half);
  }

  void _select(ExplorePin pin) {
    _controller.select(pin);
    _moveSheet(_peek);
    // The preview must not hide the price that was touched.
    final place = _mapController.camera.latLngToScreenOffset(pin.position);
    final bottom = _isWide
        ? _mapSize.height - 60
        : _mapSize.height * (1 - _peek) - _previewHeight - 40;
    final isHidden = place.dx < 40 ||
        place.dx > _mapSize.width - 40 ||
        place.dy < 100 ||
        place.dy > bottom;
    if (isHidden) {
      _moveCamera(
        pin.position,
        math.max(_mapController.camera.zoom, 13),
        Offset(_mapSize.width / 2, _mapSize.height * (_isWide ? 0.5 : 0.32)),
      );
    }
  }

  void _closePreview() {
    _controller.select(null);
    _moveSheet(_half);
  }

  Future<void> _openSearch() async {
    final outcome = await showModalBottomSheet<ExploreSearchOutcome>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ExploreColors.background,
      constraints: const BoxConstraints(maxWidth: _maxPanelWidth),
      builder: (_) => Theme(
        data: exploreTheme(),
        child: ExploreSearchSheet(
          controller: _controller,
          places: widget.places,
          isSignedIn: widget.authController.state.isAuthenticated,
        ),
      ),
    );
    if (!mounted) return;
    switch (outcome) {
      case ExploreSearchOutcome.done:
        await _moveSheet(_half);
      case ExploreSearchOutcome.signInNeeded:
        requireSignIn(
          context,
          widget.authController,
          'Connectez-vous pour utiliser la recherche DarAI.',
        );
      case null:
        break;
    }
  }

  // --- View ---

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        // The clock of the phone is above the light map, or above the dark menu.
        value: (_isMenuOpen
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(statusBarColor: Colors.transparent),
        child: _buildScreen(),
      );

  Widget _buildScreen() => Theme(
        data: exploreTheme(),
        child: Scaffold(
          key: _scaffoldKey,
          resizeToAvoidBottomInset: false,
          drawer: ExploreDrawer(
            authController: widget.authController,
            unreadController: widget.unreadController,
            onOpenDarAi: _openSearch,
          ),
          onDrawerChanged: (isOpen) => setState(() => _isMenuOpen = isOpen),
          // A swipe from the edge moves the map.
          drawerEnableOpenDragGesture: false,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= _wideLayout;
              final size = Size(
                constraints.maxWidth - (isWide ? _sidePanelWidth : 0),
                constraints.maxHeight,
              );
              if (_isWide != isWide) {
                _isWide = isWide;
                // The panel hides nothing, and the sheet comes back at half height.
                _sheetExtent.value = isWide ? 0 : _half;
              }
              final hasChanged = _mapSize != size;
              _mapSize = size;
              if (hasChanged && _isMapReady) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) {
                    _showTarget(_controller.lastTarget, isAnimated: false);
                  }
                });
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (isWide)
                    SizedBox(width: _sidePanelWidth, child: _buildSidePanel()),
                  Expanded(
                    // The same map before and after the window is resized.
                    key: const ValueKey('map'),
                    child: Stack(
                      children: [
                        Positioned.fill(child: _buildMap()),
                        _buildTopButtons(),
                        _buildFloating(size),
                        if (!isWide)
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: ConstrainedBox(
                              constraints:
                                  const BoxConstraints(maxWidth: _maxPanelWidth),
                              child: _buildSheet(),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );

  Widget _buildMap() => FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _controller.anchor.value,
          initialZoom: _zoomFor(_shownTarget),
          minZoom: MapConfig.minZoom,
          maxZoom: MapConfig.maxZoom,
          backgroundColor: MapConfig.background,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
          onMapReady: () {
            _isMapReady = true;
            // Coming back, the map shows the zone that was left.
            _showTarget(
              _controller.lastTarget,
              isAnimated: false,
            );
          },
          onMapEvent: _onMapEvent,
          onLongPress: (_, point) => _controller.choosePoint(point),
          onTap: (_, _) {
            // A route is only closed by its button.
            if (_controller.selected != null && !_route.isActive) {
              _closePreview();
            }
          },
        ),
        children: [
          Builder(builder: MapConfig.tileLayer),
          ListenableBuilder(
            listenable: _route,
            builder: (context, _) => PolylineLayer(
              polylines: [
                if (_route.route case final route?)
                  Polyline(
                    points: route.points,
                    color: ExploreColors.accentStrong,
                    strokeWidth: 5,
                    borderColor: Colors.white,
                    borderStrokeWidth: 2,
                  ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable:
                Listenable.merge([_controller, _controller.anchor, _route]),
            builder: (context, _) => CircleLayer(
              circles: [
                if (!_controller.isSearchingArea && !_route.isActive)
                  CircleMarker(
                    point: _controller.anchor.value,
                    radius: _controller.radiusKm * 1000,
                    useRadiusInMeter: true,
                    color: ExploreColors.accentStrong.withValues(alpha: 0.08),
                    borderColor:
                        ExploreColors.accentStrong.withValues(alpha: 0.6),
                    borderStrokeWidth: 1.5,
                  ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable:
                Listenable.merge([_controller, _controller.anchor, _route]),
            builder: (context, _) => MarkerLayer(
              markers: [
                if (_route.origin ?? _controller.userPosition
                    case final position?)
                  Marker(
                    point: position,
                    width: 20,
                    height: 20,
                    child: const _UserDot(),
                  ),
                if (_route.destination case final destination?) ...[
                  // The price of a chosen offer already shows the place.
                  if (_controller.selected == null)
                    Marker(
                      point: destination.position,
                      width: 48,
                      height: 48,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_on,
                        size: 48,
                        color: ExploreColors.accentStrong,
                        shadows: [Shadow(color: Colors.black38, blurRadius: 8)],
                      ),
                    ),
                ] else if (_controller.isAnchorShown)
                  Marker(
                    point: _controller.anchor.value,
                    width: AnchorPin.width,
                    height: AnchorPin.height,
                    alignment: AnchorPin.alignment,
                    child: AnchorPin(
                      title: _controller.chosenZone?.name ?? _controller.zoneName,
                      placeIcon: switch (_controller.chosenZone) {
                        final zone? when zone.isExactPlace => placeIcon(zone),
                        _ => null,
                      },
                      subtitle: _controller.isLoading || !_controller.isLoaded
                          ? 'Recherche des offres'
                          : offersLabel(_controller.result.totalInZone),
                      distance: formatDistance(
                        _controller.metersFromUser ?? _controller.radiusKm * 1000,
                      ),
                      onTap: _openSearch,
                    ),
                  ),
              ],
            ),
          ),
          // Above the pin of the zone, so that every price can be touched.
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => _buildPins(),
          ),
        ],
      );

  Widget _buildPins() {
    final result = _controller.result;
    final selected = _controller.selected;
    if (!identical(result, _markersResult) ||
        selected?.id != _markersSelectedId) {
      _markersResult = result;
      _markersSelectedId = selected?.id;
      final pins = [...result.nearby, ...result.primary];
      _markers = [
        for (final pin in pins)
          if (pin.id != selected?.id) PinMarker(pin: pin, isSelected: false),
      ];
    }
    return Stack(
      children: [
        MarkerClusterLayerWidget(
          options: MarkerClusterLayerOptions(
            markers: _markers,
            // About the width of a price, so that two of them never overlap.
            maxClusterRadius: 80,
            size: const Size(42, 42),
            disableClusteringAtZoom: 17,
            maxZoom: 16,
            // Opens a group above the sheet and the banner.
            padding: EdgeInsets.fromLTRB(
              50,
              80,
              50,
              _isWide ? 80 : _mapSize.height * 0.63,
            ),
            showPolygon: false,
            centerMarkerOnClick: false,
            markerChildBehavior: false,
            onMarkerTap: (marker) {
              if (marker is PinMarker) _select(marker.pin);
            },
            builder: (context, markers) => PinCluster(markers: markers),
          ),
        ),
        // Outside the groups: the chosen offer stays visible at every zoom.
        if (selected != null)
          MarkerLayer(markers: [PinMarker(pin: selected, isSelected: true)]),
      ],
    );
  }

  Widget _buildTopButtons() => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MapMenuButton(
                authController: widget.authController,
                unreadController: widget.unreadController,
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              Expanded(
                child: Align(heightFactor: 1, child: _buildAreaButton()),
              ),
              MapCircleButton(
                icon: Icons.view_list_rounded,
                tooltip: 'Voir en liste',
                onPressed: () => context.go(AppRoutes.listings),
              ),
            ],
          ),
        ),
      );

  /// The member decides when the offers change: moving the map only looks around.
  Widget _buildAreaButton() => ListenableBuilder(
        listenable: Listenable.merge([_controller, _route]),
        builder: (context, _) {
          final isSearching =
              _controller.isSearchingArea && _controller.isLoading;
          if (_route.isActive ||
              !(_controller.canSearchShownArea || isSearching)) {
            return const SizedBox(height: 48);
          }
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: FilledButton.icon(
                onPressed: isSearching ? null : _controller.searchShownArea,
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  elevation: 4,
                  disabledBackgroundColor: ExploreColors.surface,
                  disabledForegroundColor: ExploreColors.text,
                ),
                icon: const Icon(Icons.search_rounded, size: 20),
                label: Text(
                  isSearching ? 'Recherche…' : 'Rechercher dans cette zone',
                ),
              ),
            ),
          );
        },
      );

  Widget _buildSidePanel() => ColoredBox(
        color: ExploreColors.background,
        child: SafeArea(
          right: false,
          child: Column(
            children: [
              ListenableBuilder(
                listenable: Listenable.merge([_controller, _route]),
                builder: (context, _) =>
                    _buildDetails() ?? const SizedBox.shrink(),
              ),
              Expanded(
                child: ExploreSheet(
                  controller: _controller,
                  scrollController: _panelScroll,
                  actions: widget.actions,
                  onSearch: _openSearch,
                  onHandleTap: null,
                  onSelect: _select,
                ),
              ),
            ],
          ),
        ),
      );

  /// The route or the chosen offer: above the sheet of a phone, at the top of the panel of a computer.
  Widget? _buildDetails() {
    final selected = _controller.selected;
    if (_route.isActive) {
      return Padding(
        padding: const EdgeInsets.all(10),
        child: RoutePanel(controller: _route, onClose: _route.close),
      );
    }
    if (selected == null) return null;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: PinPreviewCard(
        key: ValueKey('preview-${selected.id}'),
        pin: selected,
        actions: widget.actions,
        onRoute: () => _controller.showRouteToOffer(selected),
        onClose: _closePreview,
      ),
    );
  }

  /// Position button, credits, then the banner or the preview, following the edge of the sheet.
  Widget _buildFloating(Size size) => ListenableBuilder(
        listenable: Listenable.merge([_sheetExtent, _controller, _route]),
        builder: (context, child) {
          final extent = _sheetExtent.value;
          final isVisible = extent <= _floatingLimit;
          final selected = _controller.selected;
          final hasBanner = selected == null &&
              !_controller.isShowingSelection &&
              !_route.isActive &&
              !_controller.isBannerDismissed;
          return Positioned(
            left: 0,
            right: 0,
            bottom: math.min(extent, _floatingLimit) * size.height -
                (hasBanner && !_isWide ? DarAiBanner.overlap : 0),
            child: IgnorePointer(
              ignoring: !isVisible,
              child: AnimatedOpacity(
                opacity: isVisible ? 1 : 0,
                duration: const Duration(milliseconds: 150),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // A price under the credits can still be touched.
                          const Flexible(
                            child: IgnorePointer(child: MapCredits()),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (selected == null &&
                                  !_route.isActive &&
                                  _controller.canShowRouteToZone) ...[
                                FilledButton.tonalIcon(
                                  onPressed: _controller.showRouteToZone,
                                  icon: const Icon(Icons.directions_rounded),
                                  label: const Text('Itinéraire'),
                                ),
                                const SizedBox(height: 10),
                              ],
                              MapCircleButton(
                                icon: AssistantButton.icon,
                                tooltip: AssistantButton.label,
                                onPressed: () => openAssistant(
                                  context,
                                  widget.authController,
                                ),
                              ),
                              const SizedBox(height: 10),
                              MapCircleButton(
                                icon: Icons.my_location_rounded,
                                tooltip: 'Revenir à ma position',
                                isBusy: _controller.isLocating,
                                onPressed: _controller.recenter,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: _maxPanelWidth),
                      child: (_isWide ? null : _buildDetails()) ??
                          (hasBanner
                              ? DarAiBanner(
                                  onOpen: _openSearch,
                                  onDismiss: _controller.dismissBanner,
                                )
                              : const SizedBox.shrink()),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

  Widget _buildSheet() => NotificationListener<DraggableScrollableNotification>(
        onNotification: (notification) {
          _sheetExtent.value = notification.extent;
          return false;
        },
        child: DraggableScrollableSheet(
          controller: _sheetController,
          initialChildSize: _half,
          minChildSize: _peek,
          maxChildSize: _full,
          snap: true,
          snapSizes: const [_half],
          expand: false,
          builder: (context, scrollController) => ExploreSheet(
            controller: _controller,
            scrollController: scrollController,
            actions: widget.actions,
            onSearch: _openSearch,
            onHandleTap: _onHandleTap,
            onSelect: _select,
          ),
        ),
      );
}

class _UserDot extends StatelessWidget {
  const _UserDot();

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Votre position',
        child: Container(
          decoration: BoxDecoration(
            color: ExploreColors.accentStrong,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6)],
          ),
        ),
      );
}
