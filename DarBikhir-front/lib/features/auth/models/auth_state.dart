import 'user_profile.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
}

class AuthState {
  const AuthState({
    required this.status,
    this.profile,
    this.errorMessage,
    this.isBusy = false,
    this.isForbidden = false,
    this.isReconnecting = false,
  });

  const AuthState.initial()
      : status = AuthStatus.initial,
        profile = null,
        errorMessage = null,
        isBusy = true,
        isForbidden = false,
        isReconnecting = false;

  final AuthStatus status;
  final UserProfile? profile;
  final String? errorMessage;
  final bool isBusy;
  final bool isForbidden;

  /// The session is kept and the app tries to open it again by itself.
  final bool isReconnecting;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && profile != null;

  AuthState copyWith({
    AuthStatus? status,
    UserProfile? profile,
    bool clearProfile = false,
    String? errorMessage,
    bool clearError = false,
    bool? isBusy,
    bool? isForbidden,
    bool? isReconnecting,
  }) {
    return AuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isBusy: isBusy ?? this.isBusy,
      isForbidden: isForbidden ?? this.isForbidden,
      isReconnecting: isReconnecting ?? this.isReconnecting,
    );
  }
}
