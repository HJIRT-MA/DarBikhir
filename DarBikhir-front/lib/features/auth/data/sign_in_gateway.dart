import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_exception.dart';

/// Addresses published by Keycloak.
class OidcEndpoints {
  const OidcEndpoints({
    required this.authorization,
    required this.token,
    this.endSession,
  });

  final String authorization;
  final String token;
  final String? endSession;
}

/// First contact with Keycloak, before each sign-in or renewal of the session.
///
/// It tries a few times, then finds out what is really wrong: Keycloak is down, or the
/// device reaches neither Keycloak nor the server of DarBikhir.
class SignInGateway {
  SignInGateway({
    required this._config,
    Dio? dio,
    this.retryDelays = const [Duration(seconds: 1), Duration(seconds: 2)],
  }) : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 5),
              ),
            );

  final AppConfig _config;
  final Dio _dio;
  final List<Duration> retryDelays;

  Future<OidcEndpoints> load() async {
    for (var attempt = 0;; attempt++) {
      try {
        return await _fetch();
      } on DioException catch (e) {
        final isTemporary = e.response == null || _isServerError(e);
        if (isTemporary && attempt < retryDelays.length) {
          logSignInProblem('attempt ${attempt + 1} failed', _describe(e));
          await Future<void>.delayed(retryDelays[attempt]);
          continue;
        }
        throw await explain(e);
      }
    }
  }

  Future<OidcEndpoints> _fetch() async {
    final response = await _dio.get<dynamic>(_config.discoveryUrl);
    final data = response.data;
    if (data is Map) {
      final authorization = data['authorization_endpoint'];
      final token = data['token_endpoint'];
      final endSession = data['end_session_endpoint'];
      if (authorization is String && token is String) {
        return OidcEndpoints(
          authorization: authorization,
          token: token,
          endSession: endSession is String ? endSession : null,
        );
      }
    }
    throw AppException.configuration(
      'Le service de connexion a donné une réponse inattendue.',
      'no OpenID Connect addresses at ${_config.discoveryUrl}',
    );
  }

  /// Turns a failed call to Keycloak into the message that fits.
  Future<AppException> explain(DioException e) async {
    final cause = _describe(e);
    if (e.type == DioExceptionType.badCertificate) {
      return _logged(AppException.network(
        'La connexion n’est pas sécurisée. Vérifiez la date du téléphone et le réseau Wi-Fi.',
        cause,
      ));
    }
    if (e.response != null) {
      return _logged(
        _isServerError(e)
            ? AppException.keycloakUnavailable(cause: cause)
            : AppException.configuration(
                'La connexion est mal configurée. Contactez l’équipe DarBikhir.',
                cause,
              ),
      );
    }
    return unreachable(cause);
  }

  /// Keycloak gave no answer: is it down, or is the device cut off from everything?
  Future<AppException> unreachable(String cause) async {
    if (await _isBackendReachable()) {
      return _logged(AppException.keycloakUnavailable(cause: cause));
    }
    return _logged(AppException.network(
      'Impossible de joindre DarBikhir. Vérifiez votre connexion internet.',
      '$cause; the backend ${_config.apiBaseUrl} is out of reach too',
    ));
  }

  Future<bool> _isBackendReachable() async {
    try {
      await _dio.get<dynamic>('${_config.apiBaseUrl}/api/v1/communities');
      return true;
    } on DioException catch (e) {
      // Any answer, even an error, proves that the network works.
      return e.response != null;
    }
  }

  bool _isServerError(DioException e) => (e.response?.statusCode ?? 0) >= 500;

  String _describe(DioException e) {
    final status = e.response?.statusCode;
    final detail = status != null ? 'HTTP $status' : (e.error ?? e.message ?? e.type.name);
    // Only the address without its parameters: they could hold a code or a token.
    final uri = e.requestOptions.uri;
    return '${uri.scheme}://${uri.authority}${uri.path}: $detail';
  }

  AppException _logged(AppException problem) {
    logSignInProblem(problem.type.name, problem.cause);
    return problem;
  }
}

/// Technical cause of a sign-in problem, for the developer. Never pass a token or a code.
void logSignInProblem(String step, String? cause) {
  debugPrint('SIGN_IN $step: ${cause ?? 'no detail'}');
}
