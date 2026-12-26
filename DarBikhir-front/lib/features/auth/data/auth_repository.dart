import 'dart:async';

import '../../../core/errors/app_exception.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_token_storage.dart';
import '../models/public_user_profile.dart';
import '../models/user_profile.dart';
import 'auth_service.dart';

class AuthRepository {
  AuthRepository({
    required this._authService,
    required this._tokenStorage,
    required this._apiClientProvider,
  });

  final AuthService _authService;
  final TokenStorage _tokenStorage;
  final ApiClient Function() _apiClientProvider;
  Completer<String?>? _refreshCompleter;

  Future<UserProfile?> restoreSession() async {
    final callbackTokens = await _authService.completePendingAuth();
    if (callbackTokens != null) {
      await _tokenStorage.saveTokens(callbackTokens);
      try {
        return await fetchCurrentUser();
      } catch (e) {
        await _tokenStorage.clearTokens();
        rethrow;
      }
    }

    final stored = await _tokenStorage.readTokens();
    if (stored == null) {
      return null;
    }

    if (stored.isAccessTokenExpired) {
      final refreshed = await refreshSession();
      if (refreshed == null) {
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

  Future<String?> refreshSession() {
    final existing = _refreshCompleter;
    if (existing != null) {
      return existing.future;
    }

    final completer = Completer<String?>();
    _refreshCompleter = completer;

    () async {
      try {
        final accessToken = await _performRefresh();
        completer.complete(accessToken);
      } catch (e, st) {
        completer.completeError(e, st);
      } finally {
        if (identical(_refreshCompleter, completer)) {
          _refreshCompleter = null;
        }
      }
    }();

    return completer.future;
  }

  Future<String?> _performRefresh() async {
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
    } on AppException catch (e) {
      if (e.type == AppErrorType.unauthorized) {
        await _tokenStorage.clearTokens();
        return null;
      }
      // Keep stored tokens on transient network/timeout/availability errors.
      rethrow;
    }
  }

  Future<UserProfile> fetchCurrentUser() async {
    final json = await _apiClientProvider().getJson('/api/v1/users/me');
    return UserProfile.fromJson(json);
  }

  Future<UserProfile> updateProfile({
    required String fullName,
    String? phone,
    String? city,
  }) async {
    final json = await _apiClientProvider().putJson('/api/v1/users/me', {
      'fullName': fullName.trim(),
      'phone': phone?.trim() ?? '',
      'city': city?.trim() ?? '',
    });
    return UserProfile.fromJson(json);
  }

  Future<UserProfile> becomeOwner() async {
    final json =
        await _apiClientProvider().postJson('/api/v1/users/me/roles/owner');
    return UserProfile.fromJson(json);
  }

  Future<PublicUserProfile> fetchPublicProfile(String userId) async {
    final json =
        await _apiClientProvider().getJson('/api/v1/users/$userId/public-profile');
    return PublicUserProfile.fromJson(json);
  }

  Future<List<UserProfile>> fetchAdminUsers() async {
    final json = await _apiClientProvider().getJson('/api/v1/admin/users');
    final content = json['content'];
    if (content is! List) {
      return const [];
    }
    return content
        .whereType<Map<String, dynamic>>()
        .map(UserProfile.fromJson)
        .toList(growable: false);
  }

  Future<void> logout() async {
    final stored = await _tokenStorage.readTokens();
    final idToken = stored?.idToken;
    await _tokenStorage.clearTokens();
    await _authService.logout(idToken: idToken);
  }
}
