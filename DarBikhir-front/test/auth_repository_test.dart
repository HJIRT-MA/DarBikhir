import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/config/app_config.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/core/network/api_client.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';
import 'package:darbikhir_front/features/auth/data/pkce_utils.dart';

class _InMemoryTokenStorage implements TokenStorage {
  _InMemoryTokenStorage([this._bundle]);

  TokenBundle? _bundle;
  int clearCalls = 0;

  @override
  Future<void> clearTokens() async {
    clearCalls++;
    _bundle = null;
  }

  @override
  Future<TokenBundle?> readTokens() async => _bundle;

  @override
  Future<void> saveTokens(TokenBundle tokens) async {
    _bundle = tokens;
  }
}

class _StubAuthService implements AuthService {
  _StubAuthService(this.onRefresh, {this.pendingCallback});

  final Future<TokenBundle> Function(String refreshToken) onRefresh;
  final Future<TokenBundle?> Function()? pendingCallback;
  int refreshCalls = 0;

  @override
  Future<TokenBundle?> completePendingAuth() =>
      pendingCallback != null ? pendingCallback!() : Future.value(null);

  @override
  Future<TokenBundle> login() => throw UnimplementedError();

  @override
  Future<void> logout({String? idToken}) async {}

  @override
  Future<TokenBundle> refresh(String refreshToken) {
    refreshCalls++;
    return onRefresh(refreshToken);
  }

  @override
  Future<TokenBundle> register() => throw UnimplementedError();
}

void main() {
  test('refreshSession keeps stored tokens on transient network errors', () async {
    final storage = _InMemoryTokenStorage(
      TokenBundle(
        accessToken: 'expired-access',
        refreshToken: 'valid-refresh',
        accessTokenExpiration: DateTime.now().toUtc().subtract(
              const Duration(minutes: 5),
            ),
      ),
    );
    final authService = _StubAuthService(
      (_) async => throw AppException.keycloakUnavailable(),
    );
    final repository = AuthRepository(
      authService: authService,
      tokenStorage: storage,
      apiClientProvider: () => throw UnimplementedError(),
    );

    await expectLater(
      repository.refreshSession(),
      throwsA(
        isA<AppException>().having(
          (e) => e.type,
          'type',
          AppErrorType.keycloakUnavailable,
        ),
      ),
    );

    expect(storage.clearCalls, 0);
    expect((await storage.readTokens())?.refreshToken, 'valid-refresh');
  });

  test('refreshSession clears tokens and returns null on unauthorized error',
      () async {
    final storage = _InMemoryTokenStorage(
      const TokenBundle(
        accessToken: 'expired-access',
        refreshToken: 'revoked-refresh',
      ),
    );
    final authService = _StubAuthService(
      (_) async => throw AppException.unauthorized(),
    );
    final repository = AuthRepository(
      authService: authService,
      tokenStorage: storage,
      apiClientProvider: () => throw UnimplementedError(),
    );

    final result = await repository.refreshSession();

    expect(result, isNull);
    expect(storage.clearCalls, 1);
    expect(await storage.readTokens(), isNull);
  });

  test('concurrent refreshSession calls share a single in-flight refresh',
      () async {
    final storage = _InMemoryTokenStorage(
      const TokenBundle(
        accessToken: 'old-access',
        refreshToken: 'valid-refresh',
      ),
    );
    final refreshCompleter = Completer<TokenBundle>();
    final authService = _StubAuthService((_) => refreshCompleter.future);
    final repository = AuthRepository(
      authService: authService,
      tokenStorage: storage,
      apiClientProvider: () => throw UnimplementedError(),
    );

    final firstFuture = repository.refreshSession();
    final secondFuture = repository.refreshSession();

    await Future<void>.delayed(Duration.zero);
    expect(authService.refreshCalls, 1);

    refreshCompleter.complete(
      const TokenBundle(
        accessToken: 'new-access',
        refreshToken: 'new-refresh',
      ),
    );

    final results = await Future.wait([firstFuture, secondFuture]);
    expect(results, ['new-access', 'new-access']);
    expect(authService.refreshCalls, 1);
    expect((await storage.readTokens())?.accessToken, 'new-access');
  });

  test('PkceUtils generates RFC 7636 S256 verifier and challenge without padding', () {
    final pair = PkceUtils.generatePair();
    final expectedChallenge = base64UrlEncode(
      sha256.convert(ascii.encode(pair.codeVerifier)).bytes,
    ).replaceAll('=', '');

    expect(pair.codeVerifier.length, greaterThanOrEqualTo(43));
    expect(pair.codeVerifier.contains('='), isFalse);
    expect(pair.codeChallenge, expectedChallenge);
    expect(pair.codeChallenge.contains('='), isFalse);
  });

  test('restoreSession persists pending OAuth callback tokens and fetches profile',
      () async {
    final storage = _InMemoryTokenStorage();
    final authService = _StubAuthService(
      (_) => throw UnimplementedError(),
      pendingCallback: () async => const TokenBundle(
        accessToken: 'web-access-token',
        refreshToken: 'web-refresh-token',
        idToken: 'web-id-token',
      ),
    );
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8081'))
      ..httpClientAdapter = _FakeProfileAdapter();
    late final ApiClient apiClient;
    final repository = AuthRepository(
      authService: authService,
      tokenStorage: storage,
      apiClientProvider: () => apiClient,
    );
    apiClient = ApiClient(
      config: const AppConfig(
        keycloakIssuer: 'http://localhost:8080/realms/darbikhir',
        keycloakClientId: 'darbikhir-mobile',
        keycloakRedirectUri: 'http://localhost:5000',
        keycloakPostLogoutRedirectUri: 'http://localhost:5000',
        apiBaseUrl: 'http://localhost:8081',
      ),
      tokenStorage: storage,
      onRefreshToken: repository.refreshSession,
      dio: dio,
    );

    final profile = await repository.restoreSession();

    expect(profile, isNotNull);
    expect(profile!.fullName, 'Youssef Web');
    expect((await storage.readTokens())?.accessToken, 'web-access-token');
  });

  test('becomeOwner posts to the owner endpoint and returns the updated roles',
      () async {
    final adapter = _FixedResponseAdapter(200, {
      'id': '33333333-3333-3333-3333-333333333333',
      'keycloakId': 'kc-owner-1',
      'fullName': 'Salma Idrissi',
      'status': 'ACTIVE',
      'roles': ['OWNER', 'USER'],
    });

    final profile = await _repositoryWith(adapter).becomeOwner();

    expect(adapter.lastRequest?.method, 'POST');
    expect(adapter.lastRequest?.uri.path, '/api/v1/users/me/roles/owner');
    expect(profile.roles, ['OWNER', 'USER']);
    expect(profile.primaryRoleCode, 'OWNER');
  });

  test('a suspended account gets an explicit message instead of a generic 403',
      () async {
    final adapter = _FixedResponseAdapter(403, {
      'status': 403,
      'error': 'ACCOUNT_SUSPENDED',
      'message': 'Account is suspended',
    });

    await expectLater(
      _repositoryWith(adapter).becomeOwner(),
      throwsA(
        isA<AppException>()
            .having((e) => e.type, 'type', AppErrorType.forbidden)
            .having((e) => e.message, 'message', contains('suspendu')),
      ),
    );
  });
}

AuthRepository _repositoryWith(HttpClientAdapter adapter) {
  final storage = _InMemoryTokenStorage(
    const TokenBundle(accessToken: 'access', refreshToken: 'refresh'),
  );
  late final ApiClient apiClient;
  final repository = AuthRepository(
    authService: _StubAuthService((_) => throw UnimplementedError()),
    tokenStorage: storage,
    apiClientProvider: () => apiClient,
  );
  apiClient = ApiClient(
    config: const AppConfig(
      keycloakIssuer: 'http://localhost:8080/realms/darbikhir',
      keycloakClientId: 'darbikhir-mobile',
      keycloakRedirectUri: 'com.darbikhir.app://login-callback',
      keycloakPostLogoutRedirectUri: 'com.darbikhir.app://logout-callback',
      apiBaseUrl: 'http://localhost:8081',
    ),
    tokenStorage: storage,
    onRefreshToken: repository.refreshSession,
    dio: Dio(BaseOptions(baseUrl: 'http://localhost:8081'))
      ..httpClientAdapter = adapter,
  );
  return repository;
}

class _FixedResponseAdapter implements HttpClientAdapter {
  _FixedResponseAdapter(this.statusCode, this.body);

  final int statusCode;
  final Map<String, dynamic> body;
  RequestOptions? lastRequest;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastRequest = options;
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}

class _FakeProfileAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    expect(options.headers['Authorization'], 'Bearer web-access-token');
    return ResponseBody.fromString(
      jsonEncode({
        'id': '22222222-2222-2222-2222-222222222222',
        'keycloakId': 'kc-web-1',
        'fullName': 'Youssef Web',
        'email': 'youssef@darbikhir.ma',
        'status': 'ACTIVE',
        'roles': ['USER'],
      }),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }
}
