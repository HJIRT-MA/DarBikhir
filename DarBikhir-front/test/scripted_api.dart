import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:darbikhir_front/core/config/app_config.dart';
import 'package:darbikhir_front/core/network/api_client.dart';

import 'fakes.dart';

/// Answers with the given status codes, in order, and records the requests.
class ScriptedAdapter implements HttpClientAdapter {
  ScriptedAdapter(this._statusCodes, this._body);

  final List<int> _statusCodes;
  final Object? _body;
  final List<RequestOptions> requests = [];
  final List<String> contentTypes = [];

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final statusCode = _statusCodes[requests.length];
    requests.add(options);
    contentTypes.add('${options.headers[Headers.contentTypeHeader]}');
    await requestStream?.drain<void>();
    return ResponseBody.fromString(
      _body == null ? '' : jsonEncode(_body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

ApiClient apiClientWith(HttpClientAdapter adapter) {
  const baseUrl = 'http://localhost:8081';
  return ApiClient(
    config: const AppConfig(
      keycloakIssuer: 'http://localhost:8080/realms/darbikhir',
      keycloakClientId: 'darbikhir-mobile',
      keycloakRedirectUri: 'com.darbikhir.app://login-callback',
      keycloakPostLogoutRedirectUri: 'com.darbikhir.app://logout-callback',
      apiBaseUrl: baseUrl,
    ),
    tokenStorage: InMemoryTokenStorage(),
    onRefreshToken: () async => 'new-token',
    dio: Dio(
      BaseOptions(
        baseUrl: baseUrl,
        sendTimeout: const Duration(seconds: 10),
        headers: const {'Content-Type': 'application/json'},
      ),
    )..httpClientAdapter = adapter,
  );
}
