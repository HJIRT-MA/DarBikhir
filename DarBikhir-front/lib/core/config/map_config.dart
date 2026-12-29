import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Where the map images come from. Any server of standard 256 px tiles works, including one of our own:
/// `--dart-define=MAP_TILE_URL=https://tiles.example.org/{z}/{x}/{y}.png --dart-define=MAP_TILE_SOFTEN=false`
class MapConfig {
  MapConfig._();

  static const tileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Calms the colors of the standard OpenStreetMap images. To disable for a server with its own clean style.
  static const isSoftened =
      bool.fromEnvironment('MAP_TILE_SOFTEN', defaultValue: true);

  /// Must stay visible on the map: it is a condition of the providers.
  static const attribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: '© Contributeurs OpenStreetMap',
  );

  static const minZoom = 5.0;
  static const maxZoom = 18.0;

  /// Fewer colors and more contrast: the streets stay white, their names get darker,
  /// and the prices stand out.
  static const _soften = ColorFilter.matrix([
    0.709, 0.492, 0.050, 0, -64, //
    0.146, 1.054, 0.050, 0, -64, //
    0.146, 0.492, 0.612, 0, -64, //
    0, 0, 0, 1, 0,
  ]);

  /// Shown while the images load.
  static const background = Color(0xFFEBE9E5);

  static Widget tileLayer(BuildContext context) {
    final layer = TileLayer(
      urlTemplate: tileUrl,
      subdomains: const ['a', 'b', 'c', 'd'],
      userAgentPackageName: 'com.darbikhir.app',
      retinaMode: tileUrl.contains('{r}') && RetinaMode.isHighDensity(context),
      // Without network, the pins stay usable on the plain background.
      tileProvider: NetworkTileProvider(silenceExceptions: true),
    );
    return isSoftened
        ? ColorFiltered(colorFilter: _soften, child: layer)
        : layer;
  }
}
