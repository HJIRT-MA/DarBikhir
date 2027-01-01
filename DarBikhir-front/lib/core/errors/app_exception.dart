enum AppErrorType {
  cancelled,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  tooManyRequests,
  network,
  timeout,
  keycloakUnavailable,
  backendUnavailable,
  configuration,
  unknown,
}

class AppException implements Exception {
  const AppException({
    required this.type,
    required this.message,
    this.cause,
    this.serverMessage,
  });

  factory AppException.cancelled() => const AppException(
        type: AppErrorType.cancelled,
        message: 'Connexion annulée.',
      );

  factory AppException.unauthorized([
    String message = 'Votre session a expiré. Veuillez vous reconnecter.',
    String? cause,
  ]) =>
      AppException(
        type: AppErrorType.unauthorized,
        message: message,
        cause: cause,
      );

  factory AppException.forbidden([
    String message =
        'Accès refusé. Vous n’avez pas les autorisations nécessaires.',
  ]) =>
      AppException(type: AppErrorType.forbidden, message: message);

  factory AppException.notFound() => const AppException(
        type: AppErrorType.notFound,
        message: 'Ce contenu n’existe plus ou n’est plus disponible.',
      );

  factory AppException.conflict() => const AppException(
        type: AppErrorType.conflict,
        message: 'Ce contenu a changé entre-temps. Actualisez la page.',
      );

  factory AppException.tooManyRequests() => const AppException(
        type: AppErrorType.tooManyRequests,
        message:
            'Vous avez fait trop d’actions en peu de temps. Réessayez plus tard.',
      );

  factory AppException.network([
    String message =
        'Impossible de se connecter au réseau. Vérifiez votre connexion.',
    String? cause,
  ]) =>
      AppException(
        type: AppErrorType.network,
        message: message,
        cause: cause,
      );

  factory AppException.timeout() => const AppException(
        type: AppErrorType.timeout,
        message: 'Le serveur met trop de temps à répondre. Veuillez réessayer.',
      );

  /// Only when Keycloak itself does not work, not for a network problem of the device.
  factory AppException.keycloakUnavailable({String? cause}) => AppException(
        type: AppErrorType.keycloakUnavailable,
        message:
            'Le service de connexion est momentanément indisponible. Réessayez dans un instant.',
        cause: cause,
      );

  factory AppException.signInFailed(String cause) => AppException(
        type: AppErrorType.unknown,
        message: 'La connexion n’a pas abouti. Veuillez réessayer.',
        cause: cause,
      );

  factory AppException.backendUnavailable([
    String message =
        'Le serveur DarBikhir est temporairement indisponible.',
  ]) =>
      AppException(type: AppErrorType.backendUnavailable, message: message);

  factory AppException.configuration([
    String message = 'Configuration OAuth2/API invalide.',
    String? cause,
  ]) =>
      AppException(
        type: AppErrorType.configuration,
        message: message,
        cause: cause,
      );

  factory AppException.unknown([
    String message = 'Une erreur inattendue est survenue.',
  ]) =>
      AppException(type: AppErrorType.unknown, message: message);

  final AppErrorType type;
  final String message;

  /// Technical reason, for the logs only.
  final String? cause;

  /// What the server answered. Only DarAI writes it for members, in their language.
  final String? serverMessage;

  AppException withServerMessage(String? text) => AppException(
        type: type,
        message: message,
        cause: cause,
        serverMessage: text,
      );

  /// The same action can work later without any change from the member.
  bool get isTemporary => switch (type) {
        AppErrorType.network ||
        AppErrorType.timeout ||
        AppErrorType.keycloakUnavailable ||
        AppErrorType.backendUnavailable =>
          true,
        _ => false,
      };

  bool get isCancelled => type == AppErrorType.cancelled;

  @override
  String toString() => 'AppException($type): $message';
}
