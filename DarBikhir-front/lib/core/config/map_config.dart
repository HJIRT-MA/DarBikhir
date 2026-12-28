import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// Where the map images come from. Any server of standard 256 px tiles works, including one of our own:
/// `--dart-define=MAP_TILE_URL=https://tiles.example.org/dark/{z}/{x}/{y}.png`
class MapConfig {
  MapConfig._();

  static const tileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue:
        'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}{r}.png',
  );

  /// Must stay visible on the map: it is a condition of both providers.
  static const attribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: '© OpenStreetMap © CARTO',
  );

  static const minZoom = 5.0;
  static const maxZoom = 18.0;

  static Widget tileLayer(BuildContext context) => TileLayer(
        urlTemplate: tileUrl,
        subdomains: const ['a', 'b', 'c', 'd'],
        userAgentPackageName: 'com.darbikhir.app',
        retinaMode: tileUrl.contains('{r}') && RetinaMode.isHighDensity(context),
        // Without network, the pins stay usable on the plain background.
        tileProvider: NetworkTileProvider(silenceExceptions: true),
      );
}
