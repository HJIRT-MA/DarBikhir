import 'package:flutter/foundation.dart';

import '../../../core/errors/app_exception.dart';
import '../data/auth_repository.dart';
import '../models/auth_state.dart';
import '../models/public_user_profile.dart';
import '../models/user_profile.dart';

class AuthController extends ChangeNotifier {
  AuthController({required this._repository});

  final AuthRepository _repository;
  AuthState _state = const AuthState.initial();
  bool _initialized = false;

  AuthState get state => _state;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    _updateState(_state.copyWith(
      status: AuthStatus.loading,
      isBusy: true,
      clearError: true,
      isForbidden: false,
    ));

    try {
      final profile = await _repository.restoreSession();
      if (profile != null) {
        _updateState(AuthState(
          status: AuthStatus.authenticated,
          profile: profile,
          isBusy: false,
        ));
      } else {
        _updateState(const AuthState(
          status: AuthStatus.unauthenticated,
          isBusy: false,
        ));
      }
    } on AppException catch (e) {
      _updateState(AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.isCancelled ? null : e.message,
        isBusy: false,
      ));
    } catch (_) {
      _updateState(const AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Impossible de restaurer la session.',
        isBusy: false,
      ));
    }
  }

  Future<void> login() => _authenticate(_repository.login);

  Future<void> register() => _authenticate(_repository.register);

  Future<void> _authenticate(Future<dynamic> Function() action) async {
    if (_state.isBusy) return;

    _updateState(_state.copyWith(
      isBusy: true,
      clearError: true,
      isForbidden: false,
    ));

    try {
      final profile = await action();
      _updateState(AuthState(
        status: AuthStatus.authenticated,
        profile: profile,
        isBusy: false,
      ));
    } on AppException catch (e) {
      if (e.isCancelled) {
        _updateState(const AuthState(
          status: AuthStatus.unauthenticated,
          isBusy: false,
        ));
      } else {
        _updateState(AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isBusy: false,
          isForbidden: e.type == AppErrorType.forbidden,
        ));
      }
    } catch (_) {
      _updateState(const AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Une erreur inattendue est survenue lors de la connexion.',
        isBusy: false,
      ));
    }
  }

  Future<void> refreshProfile() async {
    if (_state.isBusy || !_state.isAuthenticated) return;

    _updateState(_state.copyWith(
      isBusy: true,
      clearError: true,
      isForbidden: false,
    ));

    try {
      final profile = await _repository.fetchCurrentUser();
      _updateState(AuthState(
        status: AuthStatus.authenticated,
        profile: profile,
        isBusy: false,
      ));
    } on AppException catch (e) {
      if (e.type == AppErrorType.unauthorized) {
        await _repository.logout();
        _updateState(AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isBusy: false,
        ));
      } else {
        _updateState(_state.copyWith(
          errorMessage: e.message,
          isBusy: false,
          isForbidden: e.type == AppErrorType.forbidden,
        ));
      }
    } catch (_) {
      _updateState(_state.copyWith(
        errorMessage: 'Impossible d’actualiser le profil.',
        isBusy: false,
      ));
    }
  }

  Future<bool> updateProfile({
    required String fullName,
    String? phone,
    String? city,
  }) =>
      _changeProfile(
        () => _repository.updateProfile(
          fullName: fullName,
          phone: phone,
          city: city,
        ),
        failureMessage: 'Impossible de mettre à jour le profil.',
      );

  Future<bool> becomeOwner() => _changeProfile(
        _repository.becomeOwner,
        failureMessage: 'Impossible d’activer le rôle propriétaire.',
      );

  Future<bool> _changeProfile(
    Future<UserProfile> Function() action, {
    required String failureMessage,
  }) async {
    if (_state.isBusy || !_state.isAuthenticated) return false;

    _updateState(_state.copyWith(
      isBusy: true,
      clearError: true,
      isForbidden: false,
    ));

    try {
      final updated = await action();
      _updateState(AuthState(
        status: AuthStatus.authenticated,
        profile: updated,
        isBusy: false,
      ));
      return true;
    } on AppException catch (e) {
      if (e.type == AppErrorType.unauthorized) {
        await _repository.logout();
        _updateState(AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isBusy: false,
        ));
      } else {
        _updateState(_state.copyWith(
          errorMessage: e.message,
          isBusy: false,
          isForbidden: e.type == AppErrorType.forbidden,
        ));
      }
      return false;
    } catch (_) {
      _updateState(_state.copyWith(
        errorMessage: failureMessage,
        isBusy: false,
      ));
      return false;
    }
  }

  Future<void> logout() async {
    if (_state.isBusy) return;

    _updateState(_state.copyWith(
      isBusy: true,
      clearError: true,
      isForbidden: false,
    ));

    try {
      await _repository.logout();
    } finally {
      _updateState(const AuthState(
        status: AuthStatus.unauthenticated,
        isBusy: false,
      ));
    }
  }

  Future<PublicUserProfile> fetchOwnPublicProfile() async {
    final userId = _state.profile?.id;
    if (userId == null || userId.isEmpty) {
      throw AppException.unauthorized();
    }
    return _repository.fetchPublicProfile(userId);
  }

  Future<List<UserProfile>> fetchAdminUsers() async {
    try {
      return await _repository.fetchAdminUsers();
    } on AppException catch (e) {
      if (e.type == AppErrorType.unauthorized) {
        await _repository.logout();
        _updateState(AuthState(
          status: AuthStatus.unauthenticated,
          errorMessage: e.message,
          isBusy: false,
        ));
      }
      rethrow;
    }
  }

  void clearError() {
    if (_state.errorMessage != null || _state.isForbidden) {
      _updateState(_state.copyWith(clearError: true, isForbidden: false));
    }
  }

  void _updateState(AuthState next) {
    _state = next;
    notifyListeners();
  }
}
