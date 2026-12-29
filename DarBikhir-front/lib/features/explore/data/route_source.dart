import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/route_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/network/cors_warning.dart';
import '../models/travel_route.dart';

abstract interface class RouteSource {
  /// Throws an [AppException] with a message for the member.
  Future<TravelRoute> fetch({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
    CancelToken? cancelToken,
  });
}

/// Asks an OSRM server, outside DarBikhir: it must never receive the token of the member.
/// That is why it does not use `ApiClient`.
class OsrmRouteSource implements RouteSource {
  OsrmRouteSource({Dio? dio, this.url = RouteConfig.url})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                // A browser sends its own name and refuses to change it.
                headers: {if (!kIsWeb) 'User-Agent': 'com.darbikhir.app'},
              ),
            ) {
    hideCorsWarning(_dio);
  }

  /// Every turn is only visible, and light enough, on a short route.
  static const _detailedUpToMeters = 40000;

  final Dio _dio;
  final String url;

  @override
  Future<TravelRoute> fetch({
    required LatLng from,
    required LatLng to,
    required TravelMode mode,
    CancelToken? cancelToken,
  }) async {
    final isShort =
        const Distance().as(LengthUnit.Meter, from, to) <= _detailedUpToMeters;
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '${url.replaceAll('{mode}', mode.code)}/${_pair(from)};${_pair(to)}',
        queryParameters: {
          'overview': isShort ? 'full' : 'simplified',
          'geometries': 'geojson',
        },
        cancelToken: cancelToken,
      );
      return TravelRoute.fromOsrm(response.data!);
    } on DioException catch (e) {
      throw switch (e.type) {
        // OSRM answers 400 when no road joins the two places.
        DioExceptionType.badResponse when e.response?.statusCode == 400 =>
          AppException.unknown('Aucun itinéraire trouvé vers ce lieu.'),
        DioExceptionType.badResponse => AppException.unknown(
            'Le service d’itinéraire est indisponible. Réessayez plus tard.',
          ),
        DioExceptionType.connectionTimeout ||
        DioExceptionType.receiveTimeout =>
          AppException.timeout(),
        _ => AppException.network(),
      };
    }
  }

  static String _pair(LatLng point) =>
      '${point.longitude.toStringAsFixed(4)},${point.latitude.toStringAsFixed(4)}';
}
