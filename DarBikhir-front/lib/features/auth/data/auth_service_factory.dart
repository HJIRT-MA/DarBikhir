import '../../../core/config/app_config.dart';
import 'auth_service.dart';
import 'auth_service_mobile.dart'
    if (dart.library.js_interop) 'auth_service_web.dart';

AuthService createAuthService(AppConfig config) {
  return createPlatformAuthService(config);
}
