# DarBikhir — Jalon 1 Mobile UI Screen & Navigation Specification (DBK-J1-04)

> State at the end of J1. The navigation bar and the visitor screen were replaced in J2: see [`j2-listings.md`](j2-listings.md).

This document captures the implemented J1 mobile UI screens and navigation flow for **DarBikhir** (`DarBikhir-front`), matching the brand palette (`#16665D` primary green, `#17343A` dark green, `#EAF3F0` light green, `#B78639` gold accent) and keeping layouts ready for FR/AR localization (`BNF06`, `BNF07`).

## Screen Flow

```mermaid
flowchart TD
    Splash["/ (SplashScreen)\nRestore session or OAuth callback"] -->|Unauthenticated| Welcome["/welcome (WelcomeScreen)"]
    Splash -->|Authenticated| Profile["/profile (ProfileScreen)"]

    Welcome -->|"Se connecter"| KCLogin["Keycloak Hosted Login\n(PKCE S256 + Forgot Password)"]
    Welcome -->|"Créer un compte"| KCReg["Keycloak Hosted Registration\n(prompt=create, PKCE S256)"]
    Welcome -->|"Continuer en tant que visiteur"| Visitor["/visitor (VisitorDashboardScreen)\nPublic Explore + Favorites shell"]
    Welcome -->|"À propos & sécurité"| About["/about (AboutScreen)"]

    KCLogin -->|Valid token + GET /users/me| Profile
    KCReg -->|Valid token + GET /users/me| Profile

    subgraph AuthShell["AuthenticatedShell (Bottom Navigation)"]
        Profile <--> Public["/public-profile (PublicProfileScreen)"]
        Profile <--> Session["/session (SessionSecurityScreen)"]
        Public <--> Session
    end

    Profile -->|"Se déconnecter"| Welcome
    Session -->|"Se déconnecter"| Welcome
```

## Screens Verified in Code
1. **SplashScreen** (`DarBikhir-front/lib/features/splash/splash_screen.dart`): Loading indicator while restoring secure tokens or completing pending Web PKCE callback.
2. **WelcomeScreen** (`DarBikhir-front/lib/features/auth/presentation/welcome_screen.dart`): DarBikhir branding, French introduction, **Se connecter**, **Créer un compte**, **Continuer en tant que visiteur**, and **À propos & sécurité**.
3. **VisitorDashboardScreen** (`DarBikhir-front/lib/features/visitor/presentation/visitor_dashboard_screen.dart`): Unauthenticated guest browse shell (`Explorer` + `Favoris` tabs, property-type chips, search input, login prompt).
4. **AboutScreen** (`DarBikhir-front/lib/features/auth/presentation/about_screen.dart`): Explains OIDC/PKCE security and the 4 platform roles (`USER`, `OWNER`, `SEMSAR`, `ADMIN`).
5. **ProfileScreen** (`DarBikhir-front/lib/features/auth/presentation/profile_screen.dart`): Displays user name, email, role badge (`Utilisateur` / `Propriétaire` / `Professionnel` / `Administrateur`), status (`Actif` / `Suspendu`), profile edit bottom sheet (`PUT /api/v1/users/me`), **Devenir propriétaire** with confirmation for users who only have the `USER` role (`POST /api/v1/users/me/roles/owner`), navigation to public profile & session screens, and **Se déconnecter**.
6. **PublicProfileScreen** (`DarBikhir-front/lib/features/auth/presentation/public_profile_screen.dart`): Previews `GET /api/v1/users/{id}/public-profile` confirming email, phone, and `keycloakId` are never exposed.
7. **SessionSecurityScreen** (`DarBikhir-front/lib/features/auth/presentation/session_security_screen.dart`): Displays active OIDC session roles/status and tests `GET /api/v1/admin/users` RBAC (`200` for `ADMIN`, `403` otherwise).
