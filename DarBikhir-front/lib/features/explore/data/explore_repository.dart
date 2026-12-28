import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_map/flutter_map.dart' show LatLngBounds;
import 'package:latlong2/latlong.dart';

import '../../../core/network/api_client.dart';
import '../../listings/models/listing_filter.dart';
import '../models/explore.dart';

class ExploreRepository {
  ExploreRepository({required this._apiClient});

  static const _path = '/api/v1/listings/explore';

  final ApiClient _apiClient;

  /// Looks in the circle around [anchor], or in [visibleArea] when the map shows more than the circle.
  Future<ExploreResult> explore({
    required LatLng anchor,
    required double radiusKm,
    LatLngBounds? visibleArea,
    required ListingFilter filter,
    int page = 0,
    CancelToken? cancelToken,
  }) async {
    final criteria = filter.toQueryParameters()..remove('sort');
    return ExploreResult.fromJson(
      await _apiClient.getJson(
        _path,
        query: {
          if (visibleArea == null) ...{
            'lat': _degrees(anchor.latitude),
            'lng': _degrees(anchor.longitude),
            'radiusKm': radiusKm,
          } else ...{
            'minLat': _degrees(visibleArea.south),
            'maxLat': _degrees(visibleArea.north),
            'minLng': _degrees(visibleArea.west),
            'maxLng': _degrees(visibleArea.east),
            'anchorLat': _degrees(anchor.latitude),
            'anchorLng': _degrees(anchor.longitude),
          },
          ...criteria,
          'page': page,
        },
        cancelToken: cancelToken,
      ),
    );
  }

  Future<List<ExploreZone>> fetchZones() async =>
      (await _apiClient.getJsonList('$_path/zones'))
          .map(ExploreZone.fromJson)
          .toList(growable: false);

  static double _degrees(double value) =>
      double.parse(value.toStringAsFixed(4));
}
