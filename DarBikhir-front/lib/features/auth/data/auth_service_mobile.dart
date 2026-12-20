import '../../../core/config/app_config.dart';
import 'auth_service.dart';

AuthService createPlatformAuthService(AppConfig config) {
  return AppAuthService(config: config);
}
