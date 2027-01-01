import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../config/app_config.dart';
import '../errors/app_exception.dart';
import '../storage/secure_token_storage.dart';
import 'browser_streaming.dart';
import 'cors_warning.dart';

/// One event of an answer that is still being written.
typedef ServerEvent = ({String name, Map<String, dynamic> data});

typedef TokenRefreshCallback = Future<String?> Function();

class ApiClient {
  ApiClient({
    required AppConfig config,
    required this._tokenStorage,
    required this._onRefreshToken,
    this._onChanged,
    Dio? dio,
  })  : _config = config,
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
    hideCorsWarning(_dio);
    streamInBrowser(_dio);
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: _handleRequest,
        onResponse: (response, handler) {
          final request = response.requestOptions;
          // A question to DarAI changes nothing; what it does is announced by its own card.
          if (request.method != 'GET' && !request.path.contains('/chat/')) {
            _onChanged?.call();
          }
          handler.next(response);
        },
        onError: _handleError,
      ),
    );
  }

  static const _retriedKey = '_darbikhir_retried';

  final AppConfig _config;
  final TokenStorage _tokenStorage;
  final TokenRefreshCallback _onRefreshToken;

  /// Called after each request that changed something on the server.
  final void Function()? _onChanged;
  final Dio _dio;
  late final Uri? _configuredOrigin;

  Future<void> _handleRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (options.data == null) {
      // Nothing to send: in a browser, Dio warns about this limit for each request.
      options.sendTimeout = null;
    }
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
      try {
        final refreshedAccessToken = await _onRefreshToken();
        if (refreshedAccessToken != null && refreshedAccessToken.isNotEmpty) {
          final retryOptions = err.requestOptions;
          retryOptions.extra[_retriedKey] = true;
          retryOptions.headers['Authorization'] =
              'Bearer $refreshedAccessToken';
          final data = retryOptions.data;
          if (data is FormData) {
            // The body of an upload can be read only once.
            retryOptions.data = data.clone();
          }
          try {
            final response = await _dio.fetch<dynamic>(retryOptions);
            handler.resolve(response);
            return;
          } on DioException catch (retryErr) {
            handler.next(retryErr);
            return;
          }
        }
      } on AppException catch (appError) {
        handler.reject(
          DioException(
            requestOptions: err.requestOptions,
            error: appError,
            type: DioExceptionType.unknown,
          ),
        );
        return;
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

  String absoluteUrl(String path) {
    final base = _config.apiBaseUrl;
    return base.endsWith('/')
        ? '${base.substring(0, base.length - 1)}$path'
        : '$base$path';
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? query,
    CancelToken? cancelToken,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        path,
        queryParameters: query,
        cancelToken: cancelToken,
      );
      return _requireJsonBody(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<List<Map<String, dynamic>>> getJsonList(
    String path, {
    Map<String, dynamic>? query,
  }) async {
    try {
      final response =
          await _dio.get<List<dynamic>>(path, queryParameters: query);
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList(growable: false);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Uint8List> getBytes(String path) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> deleteJson(String path) async {
    try {
      final response = await _dio.delete<Map<String, dynamic>>(path);
      return _requireJsonBody(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// For endpoints that answer `204 No Content`.
  Future<void> sendWithoutBody(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      await _dio.request<void>(
        path,
        data: body,
        options: Options(method: method),
      );
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> uploadFile(
    String path,
    Uint8List bytes,
    String filename,
  ) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        path,
        data: FormData.fromMap({
          'file': MultipartFile.fromBytes(bytes, filename: filename),
        }),
        options: Options(
          contentType: Headers.multipartFormDataContentType,
          sendTimeout: const Duration(minutes: 1),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      return _requireJsonBody(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> putJson(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _dio.put<Map<String, dynamic>>(path, data: body);
      return _requireJsonBody(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(path, data: body);
      return _requireJsonBody(response);
    } on DioException catch (e) {
      throw _mapDioException(e);
    }
  }

  /// The server-sent events of the answer, as they arrive.
  Stream<ServerEvent> postForEvents(
    String path,
    Map<String, dynamic> body, {
    CancelToken? cancelToken,
  }) async* {
    final Response<ResponseBody> response;
    try {
      response = await _dio.post<ResponseBody>(
        path,
        data: body,
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          // Between two events: the server has its own shorter limit.
          receiveTimeout: const Duration(minutes: 3),
          headers: const {'Accept': 'text/event-stream, application/json'},
        ),
      );
    } on DioException catch (e) {
      await _readErrorBody(e);
      throw _mapDioException(e);
    }
    final lines = response.data!.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    var name = '';
    try {
      await for (final line in lines) {
        if (line.startsWith('event:')) {
          name = line.substring('event:'.length).trim();
        } else if (line.startsWith('data:')) {
          final data = jsonDecode(line.substring('data:'.length));
          if (data is Map<String, dynamic>) yield (name: name, data: data);
        }
      }
    } on DioException catch (e) {
      throw _mapDioException(e);
    } on FormatException {
      throw AppException.backendUnavailable();
    } on Exception catch (e) {
      // The connection stopped: each platform has its own error for that.
      throw AppException.network(
        'La connexion a été coupée. Vérifiez votre réseau et réessayez.',
        '${e.runtimeType}',
      );
    }
  }

  /// The refusal of a streamed request is a stream too, but its reason is needed.
  static Future<void> _readErrorBody(DioException e) async {
    final response = e.response;
    final body = response?.data;
    if (body is! ResponseBody) return;
    try {
      response!.data = jsonDecode(
        await utf8.decoder.bind(body.stream.cast<List<int>>()).join(),
      );
    } catch (_) {
      response!.data = null;
    }
  }

  Map<String, dynamic> _requireJsonBody(
      Response<Map<String, dynamic>> response) {
    final data = response.data;
    if (data == null) {
      throw AppException.backendUnavailable(
        'Réponse vide reçue depuis le serveur.',
      );
    }
    return data;
  }

  AppException _mapDioException(DioException e) =>
      _reasonOf(e).withServerMessage(_extractErrorMessage(e.response?.data));

  AppException _reasonOf(DioException e) {
    final underlyingError = e.error;
    if (underlyingError is AppException) {
      return underlyingError;
    }
    final status = e.response?.statusCode;
    if (status == 401) {
      return AppException.unauthorized();
    }
    if (status == 403) {
      final data = e.response?.data;
      if (data is Map && data['error'] == 'ACCOUNT_SUSPENDED') {
        return AppException.forbidden(
          'Votre compte est suspendu. Contactez l’administrateur.',
        );
      }
      return AppException.forbidden();
    }
    if (status == 404) {
      return AppException.notFound();
    }
    if (status == 409) {
      return AppException.conflict();
    }
    if (status == 429) {
      return AppException.tooManyRequests();
    }
    if (status == 400 || status == 422) {
      final data = e.response?.data;
      if (data is Map && data['error'] == 'FILE_TOO_LARGE') {
        return AppException.unknown(
            'Le fichier dépasse la taille maximale de 5 Mo.');
      }
      final serverMessage = _extractErrorMessage(data);
      return AppException.unknown(
        serverMessage ?? 'Les données saisies sont invalides.',
      );
    }
    if (status == 503) {
      final data = e.response?.data;
      if (data is Map && data['error'] == 'AUTH_SERVICE_UNAVAILABLE') {
        return AppException.keycloakUnavailable(
          cause: 'the backend cannot reach the keys of Keycloak',
        );
      }
      if (data is Map && data['error'] == 'SERVICE_UNAVAILABLE') {
        return AppException.backendUnavailable(
          'Ce service est momentanément indisponible. Réessayez plus tard.',
        );
      }
    }
    if (status != null && status >= 500) {
      return AppException.backendUnavailable();
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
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

  String? _extractErrorMessage(dynamic data) {
    if (data is! Map<String, dynamic>) {
      return null;
    }
    final details = data['details'];
    if (details is List && details.isNotEmpty) {
      return details.map((e) => e.toString()).join(', ');
    }
    final message = data['message']?.toString();
    if (message != null && message.trim().isNotEmpty) {
      return message.trim();
    }
    return null;
  }
}
