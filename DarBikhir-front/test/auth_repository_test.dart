import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';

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
  _StubAuthService(this.onRefresh);

  final Future<TokenBundle> Function(String refreshToken) onRefresh;
  int refreshCalls = 0;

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
}
