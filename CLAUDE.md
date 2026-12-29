# DarBikhir

Academic MVP (EMSI) of a Moroccan rental platform: listings, community, negotiation, tools for agents ("semsars") and an AI search. Two people work on it: `HJIRT-MA`, called "the developer" in these files, and `NabilBenB`. The work to do, in order, is in `docs/ROADMAP.md`.

## Layout

- `Darbikhir/`: Spring Boot 4.2, Java 21, Maven. One package per feature under `com.darbikhir` (`user`, `listing`, ...), plus `security`, `common`, `config`.
- `DarBikhir-front/`: Flutter app (Android, iOS, Web). One folder per feature under `lib/features`, split into `models`, `data`, `presentation`.
- `docker-compose.yml`: PostgreSQL 16, Keycloak 26.3 (realm in `docker/keycloak/`), Mailpit; the backend is in the `full-stack` profile.
- `docs/design/`: rules and screens of each milestone. `docs/report/`: text for the academic report, in French.

## Commands (Windows)

```powershell
.\start.cmd                          # everything in order, with the phone tunnel (-App none: servers only)
docker compose up -d --wait          # PostgreSQL :5432, Keycloak :8080, Mailpit :8025
cd Darbikhir; .\mvnw.cmd test        # backend tests, no Docker needed (H2)
cd Darbikhir; .\mvnw.cmd spring-boot:run   # API and Swagger UI on :8081
cd DarBikhir-front; flutter pub get; flutter analyze; flutter test
```

CI (`.github/workflows/ci.yml`) runs the backend tests, `flutter analyze` (fails on hints too), `flutter test`, Gitleaks and Trivy.

## Backend rules

- Flyway only. Never edit a migration that is already committed: add the next `V<n>__name.sql`. Hibernate only validates the schema.
- Tests run on H2 in PostgreSQL mode, production on PostgreSQL 16. Avoid native queries that return ids or enums: H2 and PostgreSQL disagree on the types.
- Idempotent inserts use `INSERT ... ON CONFLICT DO NOTHING`, never "catch the exception and retry" in the same transaction.
- Every route needs an active account unless `SecurityConfig` says otherwise. Suspended users are blocked by `ActiveAccountAuthorizationManager`.
- Roles come from the Keycloak token plus the `user_granted_roles` table. ADMIN comes from Keycloak only and must never be granted by the API.
- Another user's private resource answers `404`, not `403`, so its existence is not revealed.
- Log security events with the prefix `SECURITY_AUDIT event=...`. Never log tokens, passwords, message contents or private documents.
- Content of a suspended user is hidden from everyone else.
- Controllers stay thin, business rules live in services, responses are DTO records. Entities are never returned.
- Uploaded photos go through `PhotoProcessor`, files through `FileStorageService`.

## Flutter rules

- State is `ChangeNotifier` controllers with constructor injection. Do not add a state management package.
- HTTP goes through `ApiClient` (token, refresh, error mapping), called by a repository per feature.
- Reuse `EmptyState`, `ErrorMessage`, `PrimaryButton`, and `PagedListController` with `PagedListView` for paged lists.
- Texts shown to users are in French. Code, comments and commit messages are in English.
- In widget tests, call `pumpAndSettle()` after `enterText()` before scrolling. Fakes are in `test/fakes.dart`.

## Definition of done

1. New behaviour has tests, including the forbidden cases (other user, wrong role, suspended account, visitor).
2. Backend tests, `flutter analyze` and `flutter test` all pass. Never commit with a failing check, and never weaken or skip a test to make it pass.
3. `README.md` (endpoints), `docs/design/` and the task boxes in `docs/ROADMAP.md` are up to date.

## Git workflow

- One branch per milestone: `feat/j3-community`, `feat/j4-deal`, ... Since J5, each one has a pull request to `main`, reviewed by the other person.
- Commit after each finished step, with Conventional Commits (`feat(j3): ...`, `fix(j2): ...`, `docs: ...`), then push the branch.
- Merge into `develop` and `main` by fast-forward, only at the end of a milestone, once CI is green, the pull request is approved and the developer has tried the app. Do not use the merge button of GitHub: it creates commits that break the fast-forward, and GitHub marks the pull request as merged by itself after the push.
- Never force-push, never rewrite pushed history, never commit `.env` or any secret.
- There is an old stash (`wip-auth-profile`). Leave it alone unless asked.

## Ask before

- Choosing anything marked **DECIDE** in `docs/ROADMAP.md`.
- Adding a dependency, a paid service, or a permission in the mobile app.
- Deleting data, Docker volumes, branches or stashes.
