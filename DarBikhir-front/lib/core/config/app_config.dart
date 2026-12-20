import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig({
    required this.keycloakIssuer,
    required this.keycloakClientId,
    required this.keycloakRedirectUri,
    required this.keycloakPostLogoutRedirectUri,
    required this.apiBaseUrl,
  });

  factory AppConfig.fromEnvironment() {
    const issuer = String.fromEnvironment(
      'KEYCLOAK_ISSUER',
      defaultValue: 'http://localhost:8080/realms/darbikhir',
    );
    const clientId = String.fromEnvironment(
      'KEYCLOAK_CLIENT_ID',
      defaultValue: 'darbikhir-mobile',
    );
    const redirectUriEnv = String.fromEnvironment(
      'KEYCLOAK_REDIRECT_URI',
      defaultValue: '',
    );
    const postLogoutUriEnv = String.fromEnvironment(
      'KEYCLOAK_POST_LOGOUT_REDIRECT_URI',
      defaultValue: '',
    );
    const apiBaseUrlEnv = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: '',
    );

    final defaultWebOrigin = kIsWeb ? Uri.base.origin : '';
    final redirectUri = redirectUriEnv.isNotEmpty
        ? redirectUriEnv
        : (kIsWeb ? defaultWebOrigin : 'com.darbikhir.app://login-callback');
    final postLogoutUri = postLogoutUriEnv.isNotEmpty
        ? postLogoutUriEnv
        : (kIsWeb ? defaultWebOrigin : 'com.darbikhir.app://logout-callback');
    final apiBaseUrl = apiBaseUrlEnv.isNotEmpty
        ? apiBaseUrlEnv
        : (kIsWeb ? 'http://localhost:8081' : 'http://10.0.2.2:8081');

    return AppConfig(
      keycloakIssuer: issuer,
      keycloakClientId: clientId,
      keycloakRedirectUri: redirectUri,
      keycloakPostLogoutRedirectUri: postLogoutUri,
      apiBaseUrl: apiBaseUrl,
    );
  }

  final String keycloakIssuer;
  final String keycloakClientId;
  final String keycloakRedirectUri;
  final String keycloakPostLogoutRedirectUri;
  final String apiBaseUrl;

  String get discoveryUrl {
    final normalized = keycloakIssuer.endsWith('/')
        ? keycloakIssuer.substring(0, keycloakIssuer.length - 1)
        : keycloakIssuer;
    return '$normalized/.well-known/openid-configuration';
  }

  List<String> get scopes => const ['openid', 'profile', 'email'];

  /// Allows HTTP only in non-release local development builds.
  bool get allowInsecureConnections =>
      !kReleaseMode && keycloakIssuer.startsWith('http://');

  void validate() {
    if (keycloakIssuer.trim().isEmpty ||
        keycloakClientId.trim().isEmpty ||
        keycloakRedirectUri.trim().isEmpty ||
        apiBaseUrl.trim().isEmpty) {
      throw StateError('Configuration Keycloak ou API manquante.');
    }
    if (kReleaseMode &&
        (!keycloakIssuer.startsWith('https://') ||
            !apiBaseUrl.startsWith('https://'))) {
      throw StateError(
        'HTTPS est obligatoire en production pour Keycloak et l’API.',
      );
    }
  }
}
