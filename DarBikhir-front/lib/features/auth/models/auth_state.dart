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
  });

  const AuthState.initial()
      : status = AuthStatus.initial,
        profile = null,
        errorMessage = null,
        isBusy = true,
        isForbidden = false;

  final AuthStatus status;
  final UserProfile? profile;
  final String? errorMessage;
  final bool isBusy;
  final bool isForbidden;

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
  }) {
    return AuthState(
      status: status ?? this.status,
      profile: clearProfile ? null : (profile ?? this.profile),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      isBusy: isBusy ?? this.isBusy,
      isForbidden: isForbidden ?? this.isForbidden,
    );
  }
}
