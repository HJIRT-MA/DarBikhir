import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:web/web.dart' as web;

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/storage/secure_token_storage.dart';
import 'auth_service.dart';
import 'pkce_utils.dart';
import 'sign_in_gateway.dart';

class WebAuthService implements AuthService {
  WebAuthService({
    required this._config,
    Dio? dio,
    SignInGateway? gateway,
  })  : _gateway = gateway ?? SignInGateway(config: _config),
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 10),
              ),
            );

  static const _pendingPkceKey = 'darbikhir_pkce_pending';
  static const _oauthCallbackParams = {
    'code',
    'state',
    'session_state',
    'iss',
    'error',
    'error_description',
  };

  final AppConfig _config;
  final Dio _dio;
  final SignInGateway _gateway;
  OidcEndpoints? _cachedEndpoints;

  @override
  Future<TokenBundle?> completePendingAuth() async {
    final uri = Uri.base;
    final params = uri.queryParameters;

    final hasCallbackParams =
        params.containsKey('code') || params.containsKey('error');
    if (!hasCallbackParams) {
      return null;
    }

    _stripOAuthParamsFromBrowserUrl(uri);

    final oauthError = params['error'];
    if (oauthError != null && oauthError.isNotEmpty) {
      web.window.sessionStorage.removeItem(_pendingPkceKey);
      if (oauthError == 'access_denied') {
        throw AppException.cancelled();
      }
      final cause = 'Keycloak answered $oauthError';
      final problem = switch (oauthError) {
        'server_error' ||
        'temporarily_unavailable' =>
          AppException.keycloakUnavailable(cause: cause),
        _ => AppException.signInFailed(cause),
      };
      logSignInProblem(problem.type.name, cause);
      throw problem;
    }

    final code = params['code'];
    final state = params['state'];
    final rawPending = web.window.sessionStorage.getItem(_pendingPkceKey);
    web.window.sessionStorage.removeItem(_pendingPkceKey);

    if (code == null ||
        code.isEmpty ||
        state == null ||
        state.isEmpty ||
        rawPending == null ||
        rawPending.isEmpty) {
      throw AppException.unauthorized(
        'Session OAuth2 invalide ou expirée. Veuillez réessayer.',
      );
    }

    final Map<String, dynamic> pending;
    try {
      final decoded = jsonDecode(rawPending);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException();
      }
      pending = decoded;
    } catch (_) {
      throw AppException.unauthorized(
        'Session OAuth2 invalide ou expirée. Veuillez réessayer.',
      );
    }

    if (pending['state'] != state) {
      throw AppException.unauthorized(
        'Vérification de sécurité OAuth2 échouée. Veuillez vous reconnecter.',
      );
    }

    final codeVerifier = pending['codeVerifier'] as String?;
    final redirectUri = pending['redirectUri'] as String?;
    final tokenEndpoint = pending['tokenEndpoint'] as String?;
    if (codeVerifier == null ||
        codeVerifier.isEmpty ||
        redirectUri == null ||
        redirectUri.isEmpty ||
        tokenEndpoint == null ||
        tokenEndpoint.isEmpty) {
      throw AppException.configuration();
    }

    return _exchangeCode(
      tokenEndpoint: tokenEndpoint,
      code: code,
      codeVerifier: codeVerifier,
      redirectUri: redirectUri,
    );
  }

  @override
  Future<TokenBundle> login() => _startAuthorization();

  @override
  Future<TokenBundle> register() => _startAuthorization(prompt: 'create');

  Future<TokenBundle> _startAuthorization({String? prompt}) async {
    final endpoints = await _loadDiscovery();
    final pkce = PkceUtils.generatePair();
    final state = PkceUtils.generateState();

    web.window.sessionStorage.setItem(
      _pendingPkceKey,
      jsonEncode({
        'state': state,
        'codeVerifier': pkce.codeVerifier,
        'redirectUri': _config.keycloakRedirectUri,
        'tokenEndpoint': endpoints.token,
        'endSessionEndpoint': endpoints.endSession,
      }),
    );

    final queryParams = <String, String>{
      'client_id': _config.keycloakClientId,
      'redirect_uri': _config.keycloakRedirectUri,
      'response_type': 'code',
      'scope': _config.scopes.join(' '),
      'state': state,
      'code_challenge': pkce.codeChallenge,
      'code_challenge_method': 'S256',
      'prompt': ?prompt,
    };

    final authUri = Uri.parse(endpoints.authorization)
        .replace(queryParameters: queryParams);

    web.window.location.assign(authUri.toString());

    // The browser navigates away to Keycloak; keep caller pending until unload.
    return Completer<TokenBundle>().future;
  }

  @override
  Future<TokenBundle> refresh(String refreshToken) async {
    final endpoints = await _loadDiscovery();
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        endpoints.token,
        data: {
          'grant_type': 'refresh_token',
          'client_id': _config.keycloakClientId,
          'refresh_token': refreshToken,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      return _parseTokenResponse(
        response.data,
        fallbackRefreshToken: refreshToken,
      );
    } on DioException catch (e) {
      throw await _mapTokenDioException(e);
    }
  }

  @override
  Future<void> logout({String? idToken}) async {
    web.window.sessionStorage.removeItem(_pendingPkceKey);
    if (idToken == null || idToken.isEmpty) {
      return;
    }
    try {
      final endpoints = await _loadDiscovery();
      final endSessionEndpoint = endpoints.endSession;
      if (endSessionEndpoint == null || endSessionEndpoint.isEmpty) {
        return;
      }
      final logoutUri = Uri.parse(endSessionEndpoint).replace(
        queryParameters: {
          'id_token_hint': idToken,
          'post_logout_redirect_uri': _config.keycloakPostLogoutRedirectUri,
          'client_id': _config.keycloakClientId,
        },
      );
      web.window.location.assign(logoutUri.toString());
    } on AppException {
      // Best-effort RP-initiated logout; local credentials are already cleared.
    }
  }

  Future<TokenBundle> _exchangeCode({
    required String tokenEndpoint,
    required String code,
    required String codeVerifier,
    required String redirectUri,
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        tokenEndpoint,
        data: {
          'grant_type': 'authorization_code',
          'client_id': _config.keycloakClientId,
          'code': code,
          'redirect_uri': redirectUri,
          'code_verifier': codeVerifier,
        },
        options: Options(contentType: Headers.formUrlEncodedContentType),
      );
      return _parseTokenResponse(response.data);
    } on DioException catch (e) {
      throw await _mapTokenDioException(e);
    }
  }

  Future<OidcEndpoints> _loadDiscovery() async =>
      _cachedEndpoints ??= await _gateway.load();

  TokenBundle _parseTokenResponse(
    Map<String, dynamic>? data, {
    String? fallbackRefreshToken,
  }) {
    final accessToken = data?['access_token'] as String?;
    if (accessToken == null || accessToken.isEmpty) {
      throw AppException.signInFailed('the answer has no access token');
    }
    final expiresIn = data?['expires_in'];
    DateTime? expiration;
    if (expiresIn is int && expiresIn > 0) {
      expiration = DateTime.now().toUtc().add(Duration(seconds: expiresIn));
    }
    return TokenBundle(
      accessToken: accessToken,
      refreshToken:
          (data?['refresh_token'] as String?) ?? fallbackRefreshToken,
      idToken: data?['id_token'] as String?,
      accessTokenExpiration: expiration,
    );
  }

  Future<AppException> _mapTokenDioException(DioException e) async {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final oauthError = data is Map ? data['error']?.toString() : null;

    if (oauthError == 'invalid_client' || oauthError == 'unauthorized_client') {
      logSignInProblem('configuration', oauthError);
      return AppException.configuration(
        'La connexion est mal configurée. Contactez l’équipe DarBikhir.',
        oauthError,
      );
    }
    if (status == 401 || oauthError == 'invalid_grant') {
      logSignInProblem('unauthorized', oauthError ?? 'HTTP $status');
      return AppException.unauthorized();
    }
    return _gateway.explain(e);
  }

  void _stripOAuthParamsFromBrowserUrl(Uri uri) {
    final remaining = Map<String, String>.from(uri.queryParameters)
      ..removeWhere((key, _) => _oauthCallbackParams.contains(key));
    final cleanUri = uri.replace(
      queryParameters: remaining.isEmpty ? null : remaining,
    );
    web.window.history.replaceState(null, '', cleanUri.toString());
  }
}

AuthService createPlatformAuthService(AppConfig config) {
  return WebAuthService(config: config);
}
