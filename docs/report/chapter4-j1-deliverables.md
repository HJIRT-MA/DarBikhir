# Chapitre 4 — Livrables techniques du Jalon 1 (DBK-J1-11)

Ce document rassemble les éléments vérifiables du **Jalon 1 (Cadrage, Architecture & Authentification)** pour intégration dans le rapport PFE / EMSI 4DDSI.

> Texte à jour, numéroté comme le rapport PDF : [`corrections-rapport.tex`](corrections-rapport.tex). En cas de différence, ce fichier fait foi.

---

## §4.4.2 Intégration de l’authentification Flutter (OIDC + PKCE S256)
- **Client mobile (`AppAuthService`) :** utilise `flutter_appauth` (`13.1.0`) avec le flux **Authorization Code + PKCE (`S256`)** vers le client public Keycloak `darbikhir-mobile` sans aucun secret embarqué (`BF01`, `UC00`, `BNF01`, `BNF13`). Les jetons (`accessToken`, `refreshToken`, `idToken`, expiration) sont stockés de façon chiffrée via `flutter_secure_storage` (`SecureTokenStorage`).
- **Client Web (`WebAuthService`) :** implémentation dédiée PKCE `S256` (`PkceUtils`, `sessionStorage` éphémère, échange `authorization_code` avec `code_verifier`, nettoyage de l’URL de callback) activée par import conditionnel (`auth_service_factory.dart`) pour les démonstrations navigateur.
- **Client HTTP & Navigation :** `ApiClient` (`Dio`) injecte `Authorization: Bearer <accessToken>` uniquement vers l’origine configurée (`API_BASE_URL`) et rafraîchit le jeton une seule fois sur `401` via un verrou `Completer` dans `AuthRepository`. `GoRouter` protège `/profile`, `/public-profile` et `/session` tout en laissant `/welcome`, `/about` et `/visitor` accessibles aux visiteurs.

## §4.4.3 Sécurité Spring Boot 4.2 & Validation JWT
- **Resource Server (`SecurityConfig`) :** application sans état (`STATELESS`) configurée comme OAuth2 Resource Server JWT (`Java 21`, `Spring Boot 4.2.0`).
- **Validation stricte des jetons :**
  - Signature RS256 vérifiée via le endpoint JWKS de Keycloak (`KEYCLOAK_JWK_SET_URI`), séparé de `KEYCLOAK_ISSUER_URI` pour compatibilité Docker.
  - Validation de l’émetteur (`iss`), de la fenêtre temporelle (`exp`, `nbf`) et de l’audience API (`AudienceValidator` exigeant `aud` contenant `darbikhir-api`).
- **Contrôle d’accès RBAC & Profil PostgreSQL :**
  - `KeycloakJwtAuthenticationConverter` extrait uniquement les rôles autorisés (`USER`, `OWNER`, `SEMSAR`, `ADMIN`) depuis `realm_access.roles` et `resource_access[darbikhir-api].roles`.
  - `GET /api/v1/users/me` provisionne ou réconcilie automatiquement l’entité `User` (`users`, migration Flyway `V1__init_users.sql`) via le claim `sub` (`keycloak_id`), sans stocker de mot de passe (`BNF02`).
  - `PUT /api/v1/users/me` restreint les champs modifiables (`fullName`, `phone`, `city`), protégeant `keycloakId`, `status` et `roles`.
  - `GET /api/v1/admin/users` et `PATCH /api/v1/admin/users/{id}/status` sont réservés à `ROLE_ADMIN`.
  - Journalisation d’audit sans secrets (`SECURITY_AUDIT`, `BNF09`) dans `UserService`, `RestAuthenticationEntryPoint` (`401`), `RestAccessDeniedHandler` (`403`) et `GlobalExceptionHandler`.

## §4.4.4 Documentation API OpenAPI & Swagger UI
- Configuration `OpenApiConfig` exposant OpenAPI 3 (`/v3/api-docs`) et Swagger UI (`/swagger-ui.html`) avec schéma de sécurité HTTP Bearer JWT (`bearerAuth`) permettant de tester interactivement les routes protégées (`BNF05`).

## §4.5.1 Tests automatisés de sécurité et d’intégration
- **Backend (`mvn test` avec H2 en mode PostgreSQL + Flyway `V1`) :**
  - `DarbikhirApplicationTests` : chargement du contexte Spring, exécution Flyway et validation de schéma Hibernate (`ddl-auto: validate`).
  - `JwtSecurityTests` : rejet `401` sur jeton absent, malformé, expiré, futur (`nbf`), signature falsifiée, mauvais `iss` ou mauvais `aud` ; rejet `403` sur `/api/v1/admin/users` pour `USER`, `OWNER`, `SEMSAR` ; accès `200` pour `ADMIN` ; filtrage des rôles inconnus ; vérification des logs `SECURITY_AUDIT` sans fuite du jeton.
  - `UserControllerIntegrationTests` : provisionnement `GET /me`, immutabilité des champs protégés sur `PUT /me`, confidentialité du profil public, suspension/réactivation admin.
- **Flutter (`flutter test` & `flutter analyze`) :**
  - `auth_repository_test.dart` : maintien des jetons sur erreur réseau transitoire, nettoyage sur `401`, verrouillage d’un refresh concurrent unique, génération PKCE `S256` sans padding, restauration de callback OAuth Web.
  - `widget_test.dart` : redirection non authentifiée vers `WelcomeScreen`, navigation visiteur (`VisitorDashboardScreen`), édition du profil authentifié.

## §4.6.1 Pipeline CI de base et contrôles de sécurité (`BNF08`)
- Workflow `.github/workflows/ci.yml` déclenché sur `push` (`main`, `feat/*`) et `pull_request` (`main`) exécutant :
  1. Compilation et tests JUnit/H2 du backend (`./mvnw -B test`).
  2. Analyse statique et tests Flutter (`flutter analyze`, `flutter test`).
  3. Détection de secrets (`gitleaks/gitleaks-action`) et scan de vulnérabilités (`aquasecurity/trivy-action`, échec sur `CRITICAL`/`HIGH`).

## §4.7 Conclusion du Jalon 1
Le Jalon 1 livre une base modulaire sécurisée de bout en bout : identité externalisée dans Keycloak 26.3 (`darbikhir-realm.json`), validation OAuth2/JWT stricte dans Spring Boot 4.2, persistance des profils dans PostgreSQL 16 via Flyway, application mobile/Web Flutter avec PKCE `S256` et stockage sécurisé, couverture de tests automatisés, documentation Swagger UI et pipeline CI avec contrôles de sécurité. Le projet est prêt à ouvrir le Jalon 2 (DarMatch).
