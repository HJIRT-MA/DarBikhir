import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationProblem {
  /// The member refused, in the phone or in the browser.
  denied,

  /// The location is turned off, not supported, or takes too long.
  unavailable,
}

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;
}

/// Reads the position once, when the map needs it. It is never followed or stored.
abstract interface class LocationSource {
  /// Asks for the permission when needed. Throws a [LocationException].
  Future<LatLng> currentPosition();
}

class DeviceLocationSource implements LocationSource {
  const DeviceLocationSource();

  static const _patience = Duration(seconds: 10);

  @override
  Future<LatLng> currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationException(LocationProblem.unavailable);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationException(LocationProblem.denied);
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: _patience,
        ),
      );
      return LatLng(position.latitude, position.longitude);
    } on LocationException {
      rethrow;
    } on PermissionDeniedException {
      throw const LocationException(LocationProblem.denied);
    } catch (_) {
      throw const LocationException(LocationProblem.unavailable);
    }
  }
}
