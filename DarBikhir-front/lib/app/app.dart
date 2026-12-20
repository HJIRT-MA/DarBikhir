import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_token_storage.dart';
import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/auth_service_factory.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'router.dart';
import 'theme.dart';

class DarBikhirApp extends StatefulWidget {
  const DarBikhirApp({
    super.key,
    this.authController,
  });

  final AuthController? authController;

  @override
  State<DarBikhirApp> createState() => _DarBikhirAppState();
}

class _DarBikhirAppState extends State<DarBikhirApp> {
  late final AuthController _authController;
  late final GoRouter _router;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    if (widget.authController != null) {
      _authController = widget.authController!;
    } else {
      _ownsController = true;
      _authController = _buildDefaultController();
    }
    _router = createAppRouter(_authController);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _authController.initialize();
    });
  }

  AuthController _buildDefaultController() {
    final config = AppConfig.fromEnvironment()..validate();
    final tokenStorage = SecureTokenStorage();
    final authService = createAuthService(config);

    late final ApiClient apiClient;
    final repository = AuthRepository(
      authService: authService,
      tokenStorage: tokenStorage,
      apiClientProvider: () => apiClient,
    );
    apiClient = ApiClient(
      config: config,
      tokenStorage: tokenStorage,
      onRefreshToken: repository.refreshSession,
    );
    return AuthController(repository: repository);
  }

  @override
  void dispose() {
    _router.dispose();
    if (_ownsController) {
      _authController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'DarBikhir',
      debugShowCheckedModeBanner: false,
      theme: DarBikhirTheme.light(),
      routerConfig: _router,
    );
  }
}
