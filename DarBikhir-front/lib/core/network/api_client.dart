import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../errors/app_exception.dart';
import '../storage/secure_token_storage.dart';

typedef TokenRefreshCallback = Future<String?> Function();

class ApiClient {
  ApiClient({
    required AppConfig config,
    required TokenStorage tokenStorage,
    required TokenRefreshCallback onRefreshToken,
    Dio? dio,
  })  : _config = config,
        _tokenStorage = tokenStorage,
        _onRefreshToken = onRefreshToken,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: config.apiBaseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 10),
                sendTimeout: const Duration(seconds: 10),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    _configuredOrigin = Uri.tryParse(_config.apiBaseUrl);
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _handleRequest,
        onError: _handleError,
      ),
    );
  }

  static const _retriedKey = '_darbikhir_retried';

  final AppConfig _config;
  final TokenStorage _tokenStorage;
  final TokenRefreshCallback _onRefreshToken;
  final Dio _dio;
  late final Uri? _configuredOrigin;

  Future<void> _handleRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isTargetBackendOrigin(options.uri)) {
      final tokens = await _tokenStorage.readTokens();
      if (tokens != null && tokens.accessToken.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer ${tokens.accessToken}';
      }
    }
    handler.next(options);
  }

  Future<void> _handleError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final alreadyRetried = err.requestOptions.extra[_retriedKey] == true;

    if (statusCode == 401 &&
        !alreadyRetried &&
        _isTargetBackendOrigin(err.requestOptions.uri)) {
      final refreshedAccessToken = await _onRefreshToken();
      if (refreshedAccessToken != null && refreshedAccessToken.isNotEmpty) {
        final retryOptions = err.requestOptions;
        retryOptions.extra[_retriedKey] = true;
        retryOptions.headers['Authorization'] = 'Bearer $refreshedAccessToken';
        try {
          final response = await _dio.fetch<dynamic>(retryOptions);
          handler.resolve(response);
          return;
        } on DioException catch (retryErr) {
          handler.next(retryErr);
          return;
        }
      }
    }
    handler.next(err);
  }

  bool _isTargetBackendOrigin(Uri requestUri) {
    final origin = _configuredOrigin;
    if (origin == null) {
      return false;
    }
    if (!requestUri.hasAuthority) {
      return true;
    }
    return requestUri.scheme == origin.scheme &&
        requestUri.host == origin.host &&
        requestUri.port == origin.port;
  }

  Future<Map<String, dynamic>> getJson(String path) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(path);
      final data = response.data;
      if (data == null) {
        throw AppException.backendUnavailable(
          'Réponse vide reçue depuis le serveur.',
        );
      }
      return data;
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  AppException _mapDioException(DioException e) {
    final status = e.response?.statusCode;
    if (status == 401) {
      return AppException.unauthorized();
    }
    if (status == 403) {
      return AppException.forbidden();
    }
    if (status != null && status >= 500) {
      return AppException.backendUnavailable();
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return AppException.timeout();
      case DioExceptionType.connectionError:
        return AppException.backendUnavailable(
          'Impossible de joindre le serveur DarBikhir. Vérifiez qu’il est démarré.',
        );
      case DioExceptionType.badCertificate:
        return AppException.network('Certificat TLS invalide.');
      case DioExceptionType.cancel:
        return AppException.cancelled();
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        return AppException.network();
    }
  }
}
