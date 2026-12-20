import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/storage/secure_token_storage.dart';

abstract interface class AuthService {
  Future<TokenBundle?> completePendingAuth();
  Future<TokenBundle> login();
  Future<TokenBundle> register();
  Future<TokenBundle> refresh(String refreshToken);
  Future<void> logout({String? idToken});
}

class AppAuthService implements AuthService {
  AppAuthService({
    required this._config,
    FlutterAppAuth? appAuth,
  }) : _appAuth = appAuth ?? const FlutterAppAuth();

  final AppConfig _config;
  final FlutterAppAuth _appAuth;

  @override
  Future<TokenBundle?> completePendingAuth() async => null;

  @override
  Future<TokenBundle> login() => _authorizeAndExchange();

  @override
  Future<TokenBundle> register() => _authorizeAndExchange(
        promptValues: const ['create'],
      );

  Future<TokenBundle> _authorizeAndExchange({
    List<String>? promptValues,
  }) async {
    try {
      final response = await _appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          _config.keycloakClientId,
          _config.keycloakRedirectUri,
          discoveryUrl: _config.discoveryUrl,
          scopes: _config.scopes,
          promptValues: promptValues,
          allowInsecureConnections: _config.allowInsecureConnections,
        ),
      );
      return _toTokenBundle(response);
    } on FlutterAppAuthUserCancelledException {
      throw AppException.cancelled();
    } on FlutterAppAuthPlatformException catch (e) {
      throw _mapPlatformError(e);
    } on MissingPluginException {
      throw _unsupportedPlatformError();
    } on UnimplementedError {
      throw _unsupportedPlatformError();
    } on UnsupportedError {
      throw _unsupportedPlatformError();
    } on PlatformException catch (e) {
      throw _mapGenericPlatformException(e);
    }
  }

  @override
  Future<TokenBundle> refresh(String refreshToken) async {
    try {
      final response = await _appAuth.token(
        TokenRequest(
          _config.keycloakClientId,
          _config.keycloakRedirectUri,
          discoveryUrl: _config.discoveryUrl,
          refreshToken: refreshToken,
          scopes: _config.scopes,
          allowInsecureConnections: _config.allowInsecureConnections,
        ),
      );
      return _toTokenBundle(response, fallbackRefreshToken: refreshToken);
    } on FlutterAppAuthPlatformException catch (e) {
      throw _mapPlatformError(e);
    } on PlatformException catch (e) {
      throw _mapGenericPlatformException(e);
    }
  }

  @override
  Future<void> logout({String? idToken}) async {
    if (idToken == null || idToken.isEmpty) {
      return;
    }
    try {
      await _appAuth.endSession(
        EndSessionRequest(
          idTokenHint: idToken,
          postLogoutRedirectUrl: _config.keycloakPostLogoutRedirectUri,
          discoveryUrl: _config.discoveryUrl,
          allowInsecureConnections: _config.allowInsecureConnections,
        ),
      );
    } on FlutterAppAuthUserCancelledException {
      // Local state is already cleared; ignore user closing logout browser tab.
    } on FlutterAppAuthPlatformException {
      // Best-effort RP-initiated logout; local credentials are already cleared.
    } on MissingPluginException {
      // Best-effort logout when running on unsupported desktop/web platforms.
    } on UnimplementedError {
      // Best-effort logout when running on unsupported desktop/web platforms.
    } on PlatformException {
      // Ignore platform errors during best-effort end-session.
    }
  }

  AppException _unsupportedPlatformError() => AppException.configuration(
        'L’authentification Keycloak PKCE est uniquement supportée sur mobile (Android / iOS). '
        'Lancez l’application sur un émulateur ou appareil Android.',
      );

  TokenBundle _toTokenBundle(
    TokenResponse response, {
    String? fallbackRefreshToken,
  }) {
    final accessToken = response.accessToken;
    if (accessToken == null || accessToken.isEmpty) {
      throw AppException.keycloakUnavailable(
        'Aucun jeton d’accès valide n’a été reçu depuis Keycloak.',
      );
    }
    return TokenBundle(
      accessToken: accessToken,
      refreshToken: response.refreshToken ?? fallbackRefreshToken,
      idToken: response.idToken,
      accessTokenExpiration: response.accessTokenExpirationDateTime,
    );
  }

  AppException _mapPlatformError(FlutterAppAuthPlatformException e) {
    final code = e.code.toLowerCase();
    final oauthError = e.platformErrorDetails.error?.toLowerCase() ?? '';
    final description =
        (e.platformErrorDetails.errorDescription ?? e.message ?? '').toLowerCase();

    if (code.contains('cancel') || description.contains('cancel')) {
      return AppException.cancelled();
    }
    if (oauthError == FlutterAppAuthOAuthError.invalidGrant) {
      return AppException.unauthorized(
        'Votre session a expiré. Veuillez vous reconnecter.',
      );
    }
    if (oauthError == FlutterAppAuthOAuthError.invalidClient ||
        oauthError == FlutterAppAuthOAuthError.unauthorizedClient ||
        description.contains('redirect')) {
      return AppException.configuration(
        'La configuration du client Keycloak ou de l’URI de redirection est invalide.',
      );
    }
    if (description.contains('network') ||
        description.contains('connect') ||
        description.contains('discovery') ||
        description.contains('unable to resolve host') ||
        description.contains('failed to connect')) {
      return AppException.keycloakUnavailable();
    }
    return AppException.keycloakUnavailable(
      'Erreur lors de l’authentification avec Keycloak.',
    );
  }

  AppException _mapGenericPlatformException(PlatformException e) {
    final message = (e.message ?? '').toLowerCase();
    if (e.code.toLowerCase().contains('cancel') || message.contains('cancel')) {
      return AppException.cancelled();
    }
    if (message.contains('network') || message.contains('connect')) {
      return AppException.keycloakUnavailable();
    }
    return AppException.keycloakUnavailable(
      'Impossible de finaliser la connexion avec Keycloak.',
    );
  }
}
