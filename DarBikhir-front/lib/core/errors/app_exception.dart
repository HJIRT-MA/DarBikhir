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
  });

  factory AppException.cancelled() => const AppException(
        type: AppErrorType.cancelled,
        message: 'Connexion annulée.',
      );

  factory AppException.unauthorized([
    String message = 'Votre session a expiré. Veuillez vous reconnecter.',
  ]) =>
      AppException(type: AppErrorType.unauthorized, message: message);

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
  ]) =>
      AppException(type: AppErrorType.network, message: message);

  factory AppException.timeout() => const AppException(
        type: AppErrorType.timeout,
        message: 'Le serveur met trop de temps à répondre. Veuillez réessayer.',
      );

  factory AppException.keycloakUnavailable([
    String message =
        'Le service d’authentification Keycloak est actuellement indisponible.',
  ]) =>
      AppException(type: AppErrorType.keycloakUnavailable, message: message);

  factory AppException.backendUnavailable([
    String message =
        'Le serveur DarBikhir est temporairement indisponible.',
  ]) =>
      AppException(type: AppErrorType.backendUnavailable, message: message);

  factory AppException.configuration([
    String message = 'Configuration OAuth2/API invalide.',
  ]) =>
      AppException(type: AppErrorType.configuration, message: message);

  factory AppException.unknown([
    String message = 'Une erreur inattendue est survenue.',
  ]) =>
      AppException(type: AppErrorType.unknown, message: message);

  final AppErrorType type;
  final String message;

  bool get isCancelled => type == AppErrorType.cancelled;

  @override
  String toString() => 'AppException($type): $message';
}
