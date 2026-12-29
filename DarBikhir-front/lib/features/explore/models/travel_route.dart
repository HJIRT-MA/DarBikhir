import 'package:latlong2/latlong.dart';

enum TravelMode {
  car('car', 'En voiture'),
  foot('foot', 'À pied');

  const TravelMode(this.code, this.label);

  final String code;
  final String label;
}

class RouteDestination {
  const RouteDestination({
    required this.name,
    required this.position,
    this.isOnlyCity = false,
  });

  final String name;
  final LatLng position;

  /// The district of the offer is unknown: the route may end far from it.
  final bool isOnlyCity;
}

class TravelRoute {
  const TravelRoute({
    required this.points,
    required this.distanceMeters,
    required this.duration,
  });

  /// Answer of an OSRM server with `geometries=geojson`.
  factory TravelRoute.fromOsrm(Map<String, dynamic> json) {
    final best = (json['routes'] as List).first as Map<String, dynamic>;
    final geometry = best['geometry'] as Map<String, dynamic>;
    return TravelRoute(
      points: [
        for (final point in geometry['coordinates'] as List)
          // GeoJSON writes the longitude first.
          LatLng(
            ((point as List)[1] as num).toDouble(),
            (point[0] as num).toDouble(),
          ),
      ],
      distanceMeters: (best['distance'] as num).toDouble(),
      duration: Duration(seconds: (best['duration'] as num).round()),
    );
  }

  final List<LatLng> points;
  final double distanceMeters;
  final Duration duration;
}

/// `12 min` or `1 h 05`.
String formatDuration(Duration duration) {
  final minutes = (duration.inSeconds / 60).round();
  if (minutes < 60) return '${minutes < 1 ? 1 : minutes}\u00A0min';
  final rest = (minutes % 60).toString().padLeft(2, '0');
  return '${minutes ~/ 60}\u00A0h\u00A0$rest';
}
