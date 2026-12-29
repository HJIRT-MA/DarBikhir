import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/storage/secure_token_storage.dart';
import 'sign_in_gateway.dart';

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
    SignInGateway? gateway,
    Dio? dio,
  })  : _appAuth = appAuth ?? const FlutterAppAuth(),
        _gateway = gateway ?? SignInGateway(config: _config, dio: dio);

  final AppConfig _config;
  final FlutterAppAuth _appAuth;
  final SignInGateway _gateway;

  /// Words of Android and iOS when the server gives no answer.
  static final _noAnswer = RegExp(
    'network error|failed to connect|connectexception|connection|'
    'timeout|timed out|unknownhost|unable to resolve',
  );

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
  }) =>
      _run(
        () async => _toTokenBundle(
          await _appAuth.authorizeAndExchangeCode(
            AuthorizationTokenRequest(
              _config.keycloakClientId,
              _config.keycloakRedirectUri,
              discoveryUrl: _config.discoveryUrl,
              scopes: _config.scopes,
              promptValues: promptValues,
              allowInsecureConnections: _config.allowInsecureConnections,
            ),
          ),
        ),
      );

  @override
  Future<TokenBundle> refresh(String refreshToken) => _run(
        () async => _toTokenBundle(
          await _appAuth.token(
            TokenRequest(
              _config.keycloakClientId,
              _config.keycloakRedirectUri,
              discoveryUrl: _config.discoveryUrl,
              refreshToken: refreshToken,
              scopes: _config.scopes,
              allowInsecureConnections: _config.allowInsecureConnections,
            ),
          ),
          fallbackRefreshToken: refreshToken,
        ),
      );

  Future<TokenBundle> _run(Future<TokenBundle> Function() call) async {
    // Tries again and explains the problem before the browser opens.
    await _gateway.load();
    try {
      return await call();
    } on FlutterAppAuthUserCancelledException {
      throw AppException.cancelled();
    } on FlutterAppAuthPlatformException catch (e) {
      final details = e.platformErrorDetails;
      throw await _explain(
        code: e.code,
        error: details.error,
        description: details.errorDescription,
        rootCause: details.rootCauseDebugDescription,
      );
    } on MissingPluginException {
      throw _unsupportedPlatformError();
    } on UnimplementedError {
      throw _unsupportedPlatformError();
    } on UnsupportedError {
      throw _unsupportedPlatformError();
    } on PlatformException catch (e) {
      throw await _explain(code: e.code, description: e.message);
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
      throw _logged(AppException.signInFailed('the answer has no access token'));
    }
    return TokenBundle(
      accessToken: accessToken,
      refreshToken: response.refreshToken ?? fallbackRefreshToken,
      idToken: response.idToken,
      accessTokenExpiration: response.accessTokenExpirationDateTime,
    );
  }

  Future<AppException> _explain({
    required String code,
    String? error,
    String? description,
    String? rootCause,
  }) async {
    final text = '$code ${description ?? ''} ${rootCause ?? ''}'.toLowerCase();
    final cause = [code, error, description, rootCause].nonNulls.join(' | ');

    if (text.contains('cancel')) {
      return AppException.cancelled();
    }
    switch (error?.toLowerCase()) {
      case 'invalid_grant':
        return _logged(AppException.unauthorized(
          'Votre session a expiré. Veuillez vous reconnecter.',
          cause,
        ));
      case 'invalid_client' ||
            'unauthorized_client' ||
            'invalid_scope' ||
            'invalid_request' ||
            'unsupported_grant_type':
        return _logged(AppException.configuration(
          'La connexion est mal configurée. Contactez l’équipe DarBikhir.',
          cause,
        ));
      case 'server_error' || 'temporarily_unavailable':
        return _logged(AppException.keycloakUnavailable(cause: cause));
    }
    if (code == 'no_browser_available') {
      return _logged(AppException.configuration(
        'Aucun navigateur n’est disponible pour la connexion. Activez-en un, puis réessayez.',
        cause,
      ));
    }
    if (text.contains('id token') || text.contains('issued at time')) {
      return _logged(AppException.configuration(
        'La connexion a été refusée. Vérifiez la date et l’heure du téléphone, puis réessayez.',
        cause,
      ));
    }
    if (_noAnswer.hasMatch(text)) {
      return _gateway.unreachable(cause);
    }
    return _logged(AppException.signInFailed(cause));
  }

  AppException _logged(AppException problem) {
    logSignInProblem(problem.type.name, problem.cause);
    return problem;
  }
}
