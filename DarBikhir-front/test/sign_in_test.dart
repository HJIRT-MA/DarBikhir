import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:darbikhir_front/core/config/app_config.dart';
import 'package:darbikhir_front/core/errors/app_exception.dart';
import 'package:darbikhir_front/core/network/api_client.dart';
import 'package:darbikhir_front/core/storage/secure_token_storage.dart';
import 'package:darbikhir_front/features/auth/data/auth_repository.dart';
import 'package:darbikhir_front/features/auth/data/auth_service.dart';
import 'package:darbikhir_front/features/auth/data/sign_in_gateway.dart';
import 'package:darbikhir_front/features/auth/models/user_profile.dart';
import 'package:darbikhir_front/features/auth/presentation/auth_controller.dart';

import 'fakes.dart';

const _config = AppConfig(
  keycloakIssuer: 'http://localhost:8080/realms/darbikhir',
  keycloakClientId: 'darbikhir-mobile',
  keycloakRedirectUri: 'com.darbikhir.app://login-callback',
  keycloakPostLogoutRedirectUri: 'com.darbikhir.app://logout-callback',
  apiBaseUrl: 'http://localhost:8081',
);

const _discovery = {
  'authorization_endpoint': 'http://localhost:8080/auth',
  'token_endpoint': 'http://localhost:8080/token',
};

/// Answers for Keycloak (port 8080) and the backend (port 8081); null means "no answer".
class _Servers implements HttpClientAdapter {
  _Servers({this.keycloak = const [200], this.backend = 200});

  /// One status for each call; the last one is repeated.
  final List<int?> keycloak;
  int? backend;
  Object body = _discovery;
  int keycloakCalls = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    int? status = backend;
    if (options.uri.port == 8080) {
      final index = keycloakCalls++;
      status = keycloak[index < keycloak.length ? index : keycloak.length - 1];
    }
    if (status == null) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Connection refused',
      );
    }
    return ResponseBody.fromString(
      jsonEncode(status == 200 ? body : {'error': 'x'}),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

SignInGateway _gateway(_Servers servers) => SignInGateway(
      config: _config,
      dio: Dio()..httpClientAdapter = servers,
      retryDelays: const [Duration.zero, Duration.zero],
    );

Future<AppException> _failure(Future<Object?> call) async {
  try {
    await call;
  } on AppException catch (e) {
    return e;
  }
  fail('This call should fail');
}

class _OutageRepository extends FakeAuthRepository {
  _OutageRepository(this.answers, {this.hasSession = true});

  /// An error to throw, or a profile to return.
  final List<Object?> answers;
  final bool hasSession;
  int calls = 0;

  @override
  Future<bool> hasStoredSession() async => hasSession;

  @override
  Future<UserProfile?> restoreSession() async {
    final answer = answers[calls < answers.length ? calls : answers.length - 1];
    calls++;
    if (answer is AppException) throw answer;
    return answer as UserProfile?;
  }
}

const _member = UserProfile(
  id: 'u1',
  keycloakId: 'kc1',
  fullName: 'Salma',
  email: 'salma@example.com',
  roles: ['USER'],
  status: 'ACTIVE',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('first contact with Keycloak', () {
    test('a short outage is hidden by the retries', () async {
      final servers = _Servers(keycloak: [null, 503, 200]);

      final endpoints = await _gateway(servers).load();

      expect(endpoints.token, 'http://localhost:8080/token');
      expect(servers.keycloakCalls, 3);
    });

    test('Keycloak down while the backend answers is an outage', () async {
      final servers = _Servers(keycloak: [null]);

      final problem = await _failure(_gateway(servers).load());

      expect(problem.type, AppErrorType.keycloakUnavailable);
      expect(problem.message, contains('momentanément indisponible'));
      expect(problem.cause, contains('Connection refused'));
      expect(servers.keycloakCalls, 3);
    });

    test('nothing answers: the device is offline, Keycloak is not blamed',
        () async {
      final servers = _Servers(keycloak: [null], backend: null);

      final problem = await _failure(_gateway(servers).load());

      expect(problem.type, AppErrorType.network);
      expect(problem.message, contains('connexion internet'));
    });

    test('an error of the backend still proves that the network works',
        () async {
      final servers = _Servers(keycloak: [null], backend: 500);

      final problem = await _failure(_gateway(servers).load());

      expect(problem.type, AppErrorType.keycloakUnavailable);
    });

    test('an unknown realm is a configuration problem and is not retried',
        () async {
      final servers = _Servers(keycloak: [404]);

      final problem = await _failure(_gateway(servers).load());

      expect(problem.type, AppErrorType.configuration);
      expect(servers.keycloakCalls, 1);
    });

    test('an answer that is not Keycloak is a configuration problem', () async {
      final servers = _Servers()..body = {'hello': 'world'};

      final problem = await _failure(_gateway(servers).load());

      expect(problem.type, AppErrorType.configuration);
    });
  });

  group('answers of the phone sign-in', () {
    const channel = MethodChannel('crossingthestreams.io/flutter_appauth');

    Future<AppException> signIn(
      String code, {
      String? error,
      String? description,
      String? rootCause,
      int? backend = 200,
    }) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
        throw PlatformException(
          code: code,
          message: 'Failed',
          details: <String, String?>{
            'error': error,
            'error_description': description,
            'root_cause_debug_description': rootCause,
          },
        );
      });
      final service = AppAuthService(
        config: _config,
        gateway: _gateway(_Servers(backend: backend)),
      );
      return _failure(service.login());
    }

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('expired session', () async {
      final problem = await signIn('token_failed',
          error: 'invalid_grant', description: 'Token is not active');
      expect(problem.type, AppErrorType.unauthorized);
      expect(problem.message, contains('session a expiré'));
    });

    test('wrong clock on the phone', () async {
      final problem = await signIn('authorize_and_exchange_code_failed',
          description: 'ID Token validation error',
          rootCause: 'Issued at time is more than 10 minutes before now');
      expect(problem.message, contains('date et l’heure'));
    });

    test('no browser', () async {
      final problem = await signIn('no_browser_available');
      expect(problem.message, contains('navigateur'));
    });

    test('connection lost during the sign-in', () async {
      final problem = await signIn('authorize_and_exchange_code_failed',
          description: 'Network error',
          rootCause: 'java.net.ConnectException: Failed to connect',
          backend: null);
      expect(problem.type, AppErrorType.network);
    });

    test('wrong settings', () async {
      final problem = await signIn('authorize_failed',
          error: 'invalid_scope', description: 'Invalid scopes');
      expect(problem.type, AppErrorType.configuration);
    });

    test('any other error does not say that Keycloak is down', () async {
      final problem = await signIn('authorize_and_exchange_code_failed',
          description: 'Response state param did not match request state');
      expect(problem.type, AppErrorType.unknown);
      expect(problem.message, isNot(contains('indisponible')));
      expect(problem.cause, contains('state param'));
    });
  });

  group('return to the app during an outage', () {
    testWidgets('the session opens by itself when Keycloak returns',
        (tester) async {
      final repository = _OutageRepository([
        AppException.keycloakUnavailable(),
        AppException.keycloakUnavailable(),
        _member,
      ]);
      final controller = AuthController(repository: repository);
      addTearDown(controller.dispose);

      await controller.initialize();
      expect(controller.state.isAuthenticated, isFalse);
      expect(controller.state.isReconnecting, isTrue);
      expect(controller.state.errorMessage, contains('indisponible'));

      await tester.pump(const Duration(seconds: 3));
      expect(repository.calls, 2);
      expect(controller.state.isReconnecting, isTrue);

      // The waiting time grows: nothing happens after 3 more seconds.
      await tester.pump(const Duration(seconds: 3));
      expect(repository.calls, 2);
      await tester.pump(const Duration(seconds: 3));
      expect(controller.state.isAuthenticated, isTrue);
      expect(controller.state.isReconnecting, isFalse);
      expect(controller.state.errorMessage, isNull);

      await tester.pump(const Duration(minutes: 5));
      expect(repository.calls, 3);
    });

    testWidgets('it stops when the session is refused', (tester) async {
      final repository =
          _OutageRepository([AppException.keycloakUnavailable(), null]);
      final controller = AuthController(repository: repository);
      addTearDown(controller.dispose);

      await controller.initialize();
      await tester.pump(const Duration(seconds: 3));

      expect(controller.state.isReconnecting, isFalse);
      expect(controller.state.errorMessage, contains('session a expiré'));
      await tester.pump(const Duration(minutes: 5));
      expect(repository.calls, 2);
    });

    testWidgets('a visitor without a session is not reconnected',
        (tester) async {
      final repository = _OutageRepository(
        [AppException.keycloakUnavailable()],
        hasSession: false,
      );
      final controller = AuthController(repository: repository);
      addTearDown(controller.dispose);

      await controller.initialize();
      await tester.pump(const Duration(minutes: 5));

      expect(controller.state.isReconnecting, isFalse);
      expect(repository.calls, 1);
    });

    testWidgets('nothing runs after the controller is closed', (tester) async {
      final repository =
          _OutageRepository([AppException.keycloakUnavailable(), _member]);
      final controller = AuthController(repository: repository);

      await controller.initialize();
      controller.dispose();
      await tester.pump(const Duration(minutes: 5));

      expect(repository.calls, 1);
    });
  });

  group('new session', () {
    Future<InMemoryTokenStorage> openWith(int? backend) async {
      final storage = InMemoryTokenStorage();
      late final ApiClient client;
      final repository = AuthRepository(
        authService: _SignedInService(),
        tokenStorage: storage,
        apiClientProvider: () => client,
      );
      client = ApiClient(
        config: _config,
        tokenStorage: storage,
        onRefreshToken: () async => null,
        dio: Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
          ..httpClientAdapter = _Servers(backend: backend),
      );
      await _failure(repository.login());
      return storage;
    }

    test('is kept when the backend is out of reach', () async {
      expect(await (await openWith(null)).readTokens(), isNotNull);
    });

    test('a sign-in code is used once, then the stored session is opened',
        () async {
      final storage = InMemoryTokenStorage();
      final servers = _Servers(backend: null)
        ..body = {
          'id': 'u1',
          'keycloakId': 'kc1',
          'fullName': 'Salma',
          'email': 'salma@example.com',
          'roles': ['USER'],
          'status': 'ACTIVE',
        };
      late final ApiClient client;
      final repository = AuthRepository(
        authService: _UsedCodeService(),
        tokenStorage: storage,
        apiClientProvider: () => client,
      );
      client = ApiClient(
        config: _config,
        tokenStorage: storage,
        onRefreshToken: () async => null,
        dio: Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
          ..httpClientAdapter = servers,
      );

      // The code is exchanged, but the backend does not answer yet.
      expect((await _failure(repository.restoreSession())).isTemporary, isTrue);
      servers.backend = 200;

      expect((await repository.restoreSession())?.fullName, 'Salma');
    });

    test('a used code without a stored session is refused', () async {
      final service = _UsedCodeService();
      await service.completePendingAuth();
      final repository = AuthRepository(
        authService: service,
        tokenStorage: InMemoryTokenStorage(),
        apiClientProvider: () => throw UnimplementedError(),
      );

      final problem = await _failure(repository.restoreSession());

      expect(problem.type, AppErrorType.unauthorized);
    });

    test('is dropped when the backend refuses it', () async {
      expect(await (await openWith(403)).readTokens(), isNull);
    });
  });

  test('the backend can say that the sign-in service is down', () async {
    final client = ApiClient(
      config: _config,
      tokenStorage: InMemoryTokenStorage(),
      onRefreshToken: () async => null,
      dio: Dio(BaseOptions(baseUrl: _config.apiBaseUrl))
        ..httpClientAdapter = _UnavailableAuth(),
    );

    final problem = await _failure(client.getJson('/api/v1/users/me'));

    expect(problem.type, AppErrorType.keycloakUnavailable);
  });
}

class _SignedInService extends FakeAuthService {
  @override
  Future<TokenBundle> login() async =>
      const TokenBundle(accessToken: 'access', refreshToken: 'refresh');
}

/// The web address after a sign-in: its code works only the first time.
class _UsedCodeService extends FakeAuthService {
  bool _used = false;

  @override
  Future<TokenBundle?> completePendingAuth() async {
    if (_used) throw AppException.unauthorized();
    _used = true;
    return const TokenBundle(accessToken: 'access', refreshToken: 'refresh');
  }
}

class _UnavailableAuth implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(
        jsonEncode({'error': 'AUTH_SERVICE_UNAVAILABLE'}),
        503,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
