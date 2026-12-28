import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Where the map images come from. Any server of standard 256 px tiles works, including one of our own:
/// `--dart-define=MAP_TILE_URL=https://tiles.example.org/dark/{z}/{x}/{y}.png --dart-define=MAP_TILE_DARKEN=false`
class MapConfig {
  MapConfig._();

  static const tileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Turns light images into dark ones. To disable for a server that is already dark.
  static const isDarkened =
      bool.fromEnvironment('MAP_TILE_DARKEN', defaultValue: true);

  /// Must stay visible on the map: it is a condition of the providers.
  static const attribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: '© Contributeurs OpenStreetMap',
  );

  static const minZoom = 5.0;
  static const maxZoom = 18.0;

  /// Inverts the brightness and removes the colors, so that only the prices stand out.
  /// White becomes a dark green grey, and black a light grey.
  static const _darken = ColorFilter.matrix([
    -0.151, -0.508, -0.051, 0, 200, //
    -0.151, -0.508, -0.051, 0, 206, //
    -0.151, -0.508, -0.051, 0, 204, //
    0, 0, 0, 1, 0,
  ]);

  static Widget tileLayer(BuildContext context) {
    final layer = TileLayer(
      urlTemplate: tileUrl,
      subdomains: const ['a', 'b', 'c', 'd'],
      userAgentPackageName: 'com.darbikhir.app',
      retinaMode: tileUrl.contains('{r}') && RetinaMode.isHighDensity(context),
      // Without network, the pins stay usable on the plain background.
      tileProvider: NetworkTileProvider(silenceExceptions: true),
    );
    return isDarkened
        ? ColorFiltered(colorFilter: _darken, child: layer)
        : layer;
  }
}
