import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../app/router.dart';
import '../../../core/config/map_config.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/sign_in_prompt.dart';
import '../../notifications/presentation/notification_controllers.dart';
import '../models/explore.dart';
import 'explore_actions.dart';
import 'explore_map_controller.dart';
import 'explore_theme.dart';
import 'widgets/anchor_pin.dart';
import 'widgets/dar_ai_banner.dart';
import 'widgets/explore_drawer.dart';
import 'widgets/explore_search_sheet.dart';
import 'widgets/explore_sheet.dart';
import 'widgets/map_buttons.dart';
import 'widgets/pin_preview_card.dart';
import 'widgets/price_marker.dart';

/// First screen of the app: the offers on a map, with a sheet to search and compare.
class ExploreMapScreen extends StatefulWidget {
  const ExploreMapScreen({
    super.key,
    required this.controller,
    required this.actions,
    required this.authController,
    required this.unreadController,
  });

  final ExploreMapController controller;
  final ExploreActions actions;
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
  static const _previewHeight = 190.0;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _mapController = MapController();
  final _sheetController = DraggableScrollableController();
  final _sheetExtent = ValueNotifier<double>(_half);
  late final _cameraAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  Size _mapSize = Size.zero;
  bool _isMapReady = false;
  VoidCallback? _cameraStep;
  late CameraTarget _shownTarget = widget.controller.cameraTarget;

  ExploreResult? _markersResult;
  String? _markersSelectedId;
  List<Marker> _markers = const [];

  ExploreMapController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _controller.start());
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _cameraAnimation.dispose();
    _mapController.dispose();
    _sheetController.dispose();
    _sheetExtent.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final target = _controller.cameraTarget;
    if (!identical(target, _shownTarget)) {
      _shownTarget = target;
      _showTarget(target);
    }
  }

  // --- Camera ---

  /// The pin stays in the part of the map that the sheet and the banner do not cover.
  Offset get _focus =>
      Offset(_mapSize.width / 2, _mapSize.height * (1 - _half) * 0.55);

  double _zoomFor(CameraTarget target) {
    final pixels = math.min(_mapSize.width, _mapSize.height * (1 - _half));
    if (pixels <= 0) return 13;
    final metersPerPixel = 2.2 * target.radiusKm * 1000 / pixels;
    final zoom = math.log(
          156543 *
              math.cos(target.center.latitude * math.pi / 180) /
              metersPerPixel,
        ) /
        math.ln2;
    return zoom.clamp(MapConfig.minZoom, 16).toDouble();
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
      case MapEventSource.onDrag ||
            MapEventSource.onMultiFinger ||
            MapEventSource.flingAnimationController:
        _stopCamera();
        _controller.dragAnchor(event.camera.screenOffsetToLatLng(_focus));
      case _:
        // Wheel, double touch, keyboard: a zoom keeps the zone, unless it leaves the screen.
        _stopCamera();
        if (!_visibleArea(event.camera).contains(_controller.anchor.value)) {
          _controller.dragAnchor(event.camera.screenOffsetToLatLng(_focus));
        }
    }
    _settle(event.camera);
  }

  void _settle(MapCamera camera) {
    final area = _visibleArea(camera);
    final width = const Distance()
        .as(LengthUnit.Meter, area.northWest, area.northEast);
    final height = const Distance()
        .as(LengthUnit.Meter, area.northWest, area.southWest);
    _controller.onMapSettled(
      visibleArea: area,
      visibleRadiusKm: math.min(width, height) / 2000,
    );
  }

  LatLngBounds _visibleArea(MapCamera camera) => LatLngBounds(
        camera.screenOffsetToLatLng(Offset.zero),
        camera.screenOffsetToLatLng(
          Offset(_mapSize.width, _mapSize.height * (1 - _half)),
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
    final bottom = _mapSize.height * (1 - _peek) - _previewHeight - 40;
    final isHidden = place.dx < 40 ||
        place.dx > _mapSize.width - 40 ||
        place.dy < 100 ||
        place.dy > bottom;
    if (isHidden) {
      _moveCamera(
        pin.position,
        math.max(_mapController.camera.zoom, 13),
        Offset(_mapSize.width / 2, _mapSize.height * 0.32),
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
  Widget build(BuildContext context) => Theme(
        data: exploreTheme(),
        child: Scaffold(
          key: _scaffoldKey,
          resizeToAvoidBottomInset: false,
          drawer: ExploreDrawer(
            authController: widget.authController,
            unreadController: widget.unreadController,
            onOpenDarAi: _openSearch,
          ),
          // A swipe from the edge moves the map.
          drawerEnableOpenDragGesture: false,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final hasChanged = _mapSize != size;
              _mapSize = size;
              if (hasChanged && _isMapReady) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _showTarget(_shownTarget, isAnimated: false);
                });
              }
              return Stack(
                children: [
                  Positioned.fill(child: _buildMap()),
                  _buildTopButtons(),
                  _buildFloating(size),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: _maxPanelWidth),
                      child: _buildSheet(),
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
          backgroundColor: ExploreColors.background,
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
          ),
          onMapReady: () {
            _isMapReady = true;
            // Coming back, the map shows the zone that was left.
            _showTarget(
              CameraTarget(_controller.anchor.value, _controller.radiusKm),
              isAnimated: false,
            );
          },
          onMapEvent: _onMapEvent,
          onTap: (_, _) {
            if (_controller.selected != null) _closePreview();
          },
        ),
        children: [
          Builder(builder: MapConfig.tileLayer),
          ListenableBuilder(
            listenable: Listenable.merge([_controller, _controller.anchor]),
            builder: (context, _) => CircleLayer(
              circles: [
                if (!_controller.isSearchingVisibleArea)
                  CircleMarker(
                    point: _controller.anchor.value,
                    radius: _controller.radiusKm * 1000,
                    useRadiusInMeter: true,
                    color: ExploreColors.accent.withValues(alpha: 0.06),
                    borderColor: ExploreColors.accent.withValues(alpha: 0.4),
                    borderStrokeWidth: 1,
                  ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([_controller, _controller.anchor]),
            builder: (context, _) => MarkerLayer(
              markers: [
                if (_controller.userPosition case final position?)
                  Marker(
                    point: position,
                    width: 20,
                    height: 20,
                    child: const _UserDot(),
                  ),
                Marker(
                  point: _controller.anchor.value,
                  width: AnchorPin.width,
                  height: AnchorPin.height,
                  alignment: AnchorPin.alignment,
                  child: AnchorPin(
                    title: _controller.isMoving ? '…' : _controller.zoneName,
                    subtitle: _controller.isMoving || !_controller.isLoaded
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
            padding: EdgeInsets.fromLTRB(50, 80, 50, _mapSize.height * 0.63),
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
              MapCircleButton(
                icon: Icons.view_list_rounded,
                tooltip: 'Voir en liste',
                onPressed: () => context.go(AppRoutes.listings),
              ),
            ],
          ),
        ),
      );

  /// Position button, credits, then the banner or the preview, following the edge of the sheet.
  Widget _buildFloating(Size size) => ListenableBuilder(
        listenable: Listenable.merge([_sheetExtent, _controller]),
        builder: (context, child) {
          final extent = _sheetExtent.value;
          final isVisible = extent <= _floatingLimit;
          final selected = _controller.selected;
          final hasBanner = selected == null && !_controller.isBannerDismissed;
          return Positioned(
            left: 0,
            right: 0,
            bottom: math.min(extent, _floatingLimit) * size.height -
                (hasBanner ? DarAiBanner.overlap : 0),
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
                            child: IgnorePointer(child: _Credits()),
                          ),
                          MapCircleButton(
                            icon: Icons.my_location_rounded,
                            tooltip: 'Revenir à ma position',
                            isBusy: _controller.isLocating,
                            onPressed: _controller.recenter,
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: _maxPanelWidth),
                      child: selected != null
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                              child: PinPreviewCard(
                                key: ValueKey('preview-${selected.id}'),
                                pin: selected,
                                actions: widget.actions,
                                onClose: _closePreview,
                              ),
                            )
                          : hasBanner
                              ? DarAiBanner(
                                  onOpen: _openSearch,
                                  onDismiss: _controller.dismissBanner,
                                )
                              : const SizedBox.shrink(),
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
            color: ExploreColors.accent,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 6)],
          ),
        ),
      );
}

class _Credits extends StatelessWidget {
  const _Credits();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(color: Color(0xB3121716)),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          child: Text(
            MapConfig.attribution,
            style: TextStyle(color: ExploreColors.mutedText, fontSize: 10),
          ),
        ),
      );
}
