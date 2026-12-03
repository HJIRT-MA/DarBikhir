import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_token_storage.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';

class AuthRepository {
  AuthRepository({
    required AuthService authService,
    required TokenStorage tokenStorage,
    required ApiClient Function() apiClientProvider,
  })  : _authService = authService,
        _tokenStorage = tokenStorage,
        _apiClientProvider = apiClientProvider;

  final AuthService _authService;
  final TokenStorage _tokenStorage;
  final ApiClient Function() _apiClientProvider;

  Future<UserProfile?> restoreSession() async {
    final stored = await _tokenStorage.readTokens();
    if (stored == null) {
      return null;
    }

    if (stored.isAccessTokenExpired) {
      final refreshed = await refreshSession();
      if (refreshed == null) {
        await _tokenStorage.clearTokens();
        return null;
      }
    }

    try {
      return await fetchCurrentUser();
    } on AppException catch (e) {
      if (e.type == AppErrorType.unauthorized) {
        await _tokenStorage.clearTokens();
        return null;
      }
      rethrow;
    }
  }

  Future<UserProfile> login() async {
    final tokens = await _authService.login();
    await _tokenStorage.saveTokens(tokens);
    try {
      return await fetchCurrentUser();
    } catch (e) {
      await _tokenStorage.clearTokens();
      rethrow;
    }
  }

  Future<UserProfile> register() async {
    final tokens = await _authService.register();
    await _tokenStorage.saveTokens(tokens);
    try {
      return await fetchCurrentUser();
    } catch (e) {
      await _tokenStorage.clearTokens();
      rethrow;
    }
  }

  Future<String?> refreshSession() async {
    final stored = await _tokenStorage.readTokens();
    final refreshToken = stored?.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      await _tokenStorage.clearTokens();
      return null;
    }
    try {
      final updated = await _authService.refresh(refreshToken);
      await _tokenStorage.saveTokens(updated);
      return updated.accessToken;
    } on AppException {
      await _tokenStorage.clearTokens();
      return null;
    }
  }

  Future<UserProfile> fetchCurrentUser() async {
    final json = await _apiClientProvider().getJson('/api/v1/users/me');
    return UserProfile.fromJson(json);
  }

  Future<void> logout() async {
    final stored = await _tokenStorage.readTokens();
    final idToken = stored?.idToken;
    await _tokenStorage.clearTokens();
    await _authService.logout(idToken: idToken);
  }
}
