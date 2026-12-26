# DarBikhir Mobile (Flutter)

Flutter client for **DarBikhir**: Android and iOS through `flutter_appauth`, plus a Web build for browser demos (`WebAuthService`, same Authorization Code + PKCE `S256` flow).

## Authentication Flow

- Connects directly to **Keycloak** (`darbikhir` realm, `darbikhir-mobile` public client) using **OIDC Authorization Code Flow + PKCE (`S256`)** via `flutter_appauth`.
- Stores `accessToken`, `refreshToken`, `idToken`, and expiration in `FlutterSecureStorage` (`lib/core/storage/secure_token_storage.dart`).
- Calls the Spring Boot OAuth2 Resource Server with `Authorization: Bearer <accessToken>` via `Dio` (`lib/core/network/api_client.dart`), automatically refreshing once on `401` using a single-flight lock (`Completer<String?>`) in `AuthRepository`.
- Redirect URIs: `com.darbikhir.app://login-callback` and `com.darbikhir.app://logout-callback` (configured in `android/app/build.gradle.kts` via `appAuthRedirectScheme` and `ios/Runner/Info.plist` via `CFBundleURLTypes`).

## Local Development Setup

### Android Emulator (Recommended)
Keycloak validates the `iss` claim against `http://localhost:8080/realms/darbikhir`. Use `adb reverse` so the Android emulator reaches host `localhost:8080` and `localhost:8081` while keeping `iss` consistent:

```bash
adb reverse tcp:8080 tcp:8080
adb reverse tcp:8081 tcp:8081
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:8081
```

*(Note: Debug cleartext HTTP for `localhost`, `127.0.0.1`, and `10.0.2.2` is restricted to `android/app/src/debug/res/xml/network_security_config.xml`. Release builds require HTTPS in `AppConfig.validate()`.)*

### Tests

```bash
flutter test
```
