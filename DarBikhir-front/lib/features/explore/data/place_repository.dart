import 'package:dio/dio.dart' show CancelToken;
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import '../models/explore.dart';

/// Real places of Morocco: schools, offices, shops, streets... For members only.
class PlaceRepository {
  PlaceRepository({required this._apiClient});

  final ApiClient _apiClient;

  /// The places close to [near] come first. Only about one kilometer of precision is sent.
  Future<PlaceSearchResult> search(
    String text, {
    required LatLng near,
    CancelToken? cancelToken,
  }) async =>
      PlaceSearchResult.fromJson(
        await _apiClient.getJson(
          '/api/v1/places/search',
          query: {
            'q': text,
            'lat': _kilometer(near.latitude),
            'lng': _kilometer(near.longitude),
          },
          cancelToken: cancelToken,
        ),
      );

  static double _kilometer(double degrees) =>
      double.parse(degrees.toStringAsFixed(2));
}
