# DarBikhir

Academic MVP of **DarBikhir**, a Moroccan real estate platform (authentication, rental listings, community and moderation, private negotiation, semsar verification and prospects), implemented as a **Spring Boot modular monolith** acting as an **OAuth2 Resource Server** backed by **Keycloak (OIDC + JWT)** and **PostgreSQL**.

---

## 1. Architecture Overview

- **Identity Provider**: Keycloak (`darbikhir` realm) handles user registration, login, password reset / account recovery, logout, and JWT issuance.
- **Flutter Client**: Public OIDC client (`darbikhir-mobile`) authenticating via **Authorization Code Flow + PKCE (S256)** without storing any client secret.
- **Spring Boot Resource Server**: Validates JWT signatures, issuer (`iss`), expiration (`exp`), not-before (`nbf`), and intended API audience (`aud = darbikhir-api`), maps Keycloak roles into Spring Security authorities, and stores/reconciles business profiles in PostgreSQL.
- **Database**: PostgreSQL with **Flyway** migrations (`V1__init_users.sql`, `V2__user_granted_roles.sql`, `V3__listings.sql`, `V4__communities.sql`, `V5__reports.sql`, `V6__automatic_hiding.sql`, `V7__conversations.sql`, `V8__offers_and_visits.sql`, `V9__notifications.sql`, `V10__semsar_applications.sql`, `V11__professional_profiles.sql`, `V12__prospects.sql`, `V13__listing_positions.sql`, `V14__listing_chosen_place.sql`, `V15__community_members.sql`, `V16__post_details.sql`, `V17__nested_comments.sql`) and Hibernate schema validation (`ddl-auto: validate`).

```mermaid
flowchart LR
    Flutter["Flutter App\n(darbikhir-mobile, PKCE S256)"] -->|"1. Auth Code + PKCE\nRegister / Login / Reset / Logout"| KC["Keycloak\nRealm: darbikhir"]
    KC -->|"2. Access Token (JWT)\naud=darbikhir-api, roles"| Flutter
    Flutter -->|"3. GET /api/v1/users/me\nAuthorization: Bearer <token>"| API["Spring Boot Backend\nOAuth2 Resource Server"]
    API -->|"4. Validate JWKS\n(sig, iss, exp, nbf, aud)"| KC
    API -->|"5. Read / Provision Profile\n(Flyway + JPA)"| DB[("PostgreSQL\ndarbikhir")]
```

---

## 2. Project Structure

```text
DarBikhir/
├── .github/
│   ├── PULL_REQUEST_TEMPLATE.md            # PR checklist & Global DoD
│   └── workflows/ci.yml                    # Backend JUnit, Flutter analyze/test, Gitleaks & Trivy CI
├── docker-compose.yml                      # PostgreSQL + Keycloak (+ optional full-stack backend)
├── .env.example                            # Environment variable template (do not commit .env)
├── docker/
│   └── keycloak/
│       ├── darbikhir-realm.json            # Realm import: roles, darbikhir-mobile (PKCE), darbikhir-api
│       └── init-db.sh                      # Creates the database of Keycloak in PostgreSQL
├── start.cmd                               # Starts the whole project in the right order
├── scripts/                                # Start, phone tunnel, move of Keycloak to PostgreSQL
├── infra/README.md                         # Infrastructure index
├── docs/
│   ├── ROADMAP.md                          # Work to do, in order
│   ├── design/                             # Rules and screens of each milestone
│   └── report/                             # Text for the report & Table 1.4 schedule tracker
├── README.md
├── DarBikhir-front/                        # Flutter client (Mobile PKCE via AppAuth + Web PKCE S256)
└── Darbikhir/                              # Spring Boot 4.2.0 / Java 21 Maven project
    ├── Dockerfile
    ├── pom.xml
    └── src/
        ├── main/
        │   ├── java/com/darbikhir/
        │   │   ├── DarbikhirApplication.java
        │   │   ├── ai/                     # DarAI natural-language search (LLM + rule-based fallback)
        │   │   ├── chat/                   # Assistant: local model, tools, streamed answers
        │   │   ├── config/                 # AppProperties, OpenApiConfig
        │   │   ├── security/               # SecurityConfig, KeycloakJwtAuthenticationConverter, AudienceValidator, 401/403 handlers
        │   │   ├── common/                 # GlobalExceptionHandler, ApiErrorResponse, PageResponse, photo processing and storage, rate limits
        │   │   ├── community/              # Communities, members, posts, comments and votes
        │   │   ├── crm/                    # Prospects and dashboard of a semsar
        │   │   ├── deal/                   # Conversations, contact blocking, offers and visits
        │   │   ├── explore/                # Map: offers of an area and known places
        │   │   ├── listing/                # Listings: search, owner space, photos, favorites
        │   │   ├── moderation/             # Reports and decisions of the moderators
        │   │   ├── notification/           # Notifications shown in the app
        │   │   ├── place/                  # Search of real places (Photon, OpenStreetMap)
        │   │   ├── pro/                    # Professional profile and public page of a semsar
        │   │   ├── user/                   # User entity, repository, service, UserController, AdminUserController
        │   │   └── verification/           # Semsar applications, private documents and decisions
        │   └── resources/
        │       ├── application.yml
        │       └── db/migration/
        │           ├── V1__init_users.sql
        │           ├── V2__user_granted_roles.sql
        │           ├── V3__listings.sql
        │           ├── V4__communities.sql
        │           ├── V5__reports.sql
        │           ├── V6__automatic_hiding.sql
        │           ├── V7__conversations.sql
        │           ├── V8__offers_and_visits.sql
        │           ├── V9__notifications.sql
        │           ├── V10__semsar_applications.sql
        │           ├── V11__professional_profiles.sql
        │           ├── V12__prospects.sql
        │           ├── V13__listing_positions.sql
        │           ├── V14__listing_chosen_place.sql
        │           ├── V15__community_members.sql
        │           ├── V16__post_details.sql
        │           └── V17__nested_comments.sql
        └── test/
            ├── java/com/darbikhir/         # Security, account, listing, photo, community, moderation, negotiation, notification, verification and CRM tests
            └── resources/application-test.yml
```

---

## 3. Prerequisites

- **Java 21** (JDK 21)
- **Maven** (or the included `./mvnw` / `mvnw.cmd` inside `Darbikhir/`)
- **Docker** and **Docker Compose**

---

## 4. Environment Configuration

Copy `.env.example` to `.env` at the repository root and set strong development passwords:

```bash
cp .env.example .env
```

Key variables (all configurable via environment variables; never commit `.env`):

| Variable | Default | Purpose |
|---|---|---|
| `DB_URL` | `jdbc:postgresql://localhost:5432/darbikhir` | PostgreSQL JDBC URL |
| `DB_USERNAME` | `darbikhir` | PostgreSQL user |
| `DB_PASSWORD` | `darbikhir_dev` | PostgreSQL password |
| `KEYCLOAK_ISSUER_URI` | `http://localhost:8080/realms/darbikhir` | Expected `iss` claim |
| `KEYCLOAK_JWK_SET_URI` | `http://localhost:8080/realms/darbikhir/protocol/openid-connect/certs` | JWKS endpoint |
| `KEYCLOAK_DB_NAME`, `KEYCLOAK_DB_USERNAME` | `keycloak` | Database and user of Keycloak in PostgreSQL |
| `KEYCLOAK_DB_PASSWORD` | `keycloak_dev` | Password of this user |
| `KEYCLOAK_PUBLIC_URL` | `http://localhost:8080` | Address of Keycloak seen by the app, written in the tokens (`iss`) |
| `KEYCLOAK_KEYS_CACHE` | `5m` | How often the backend refreshes the public keys of Keycloak |
| `KEYCLOAK_KEYS_OUTAGE_TOLERANCE` | `1h` | How long the last known keys stay usable when Keycloak does not answer |
| `KEYCLOAK_TIMEOUT` | `2s` | Time to wait for an answer of Keycloak, tried twice |
| `KEYCLOAK_API_AUDIENCE` | `darbikhir-api` | Required `aud` claim |
| `KEYCLOAK_RESOURCE_CLIENT_ID` | `darbikhir-api` | Client ID for `resource_access` role mapping |
| `CORS_ALLOWED_ORIGINS` | `http://localhost:*,http://127.0.0.1:*,http://10.0.2.2:8081` | Allowed dev origins |
| `STORAGE_ROOT` | `./storage` | Folder of the listing photos and of the private verification documents (a Docker volume with `--profile full-stack`) |
| `REPORTS_BEFORE_HIDING` | `50` | Open reports from different members that hide a post automatically; use a small value for a demo |
| `OFFER_VALIDITY` | `3d` | Time to answer an offer before it expires (`2m` for a demo) |
| `AI_PROVIDER` | `rule-based` | `rule-based` (offline) or `llm` (with automatic rule-based fallback) |
| `AI_LLM_ENDPOINT` | empty | Chat Completions URL when `AI_PROVIDER=llm` |
| `AI_LLM_API_KEY` | empty | API key for LLM provider (set in `.env` only, never committed) |
| `AI_LLM_MODEL` | empty | Model identifier when `AI_PROVIDER=llm` |
| `AI_TIMEOUT` | `4s` | Timeout before DarAI falls back to the deterministic rule-based parser |
| `CHAT_MODEL_URL` | `http://localhost:11434` | Address of Ollama for the assistant; empty to turn it off |
| `CHAT_MODEL` | `qwen3.5:4b` | Model of the assistant, downloaded once with `ollama pull` |
| `CHAT_TIMEOUT` | `90s` | Limit for one answer of the model, including its loading |
| `CHAT_MESSAGES_PER_HOUR` | `40` | Messages to the assistant per member |
| `PLACE_SEARCH_URL` | `https://photon.komoot.io/api/` | Photon server (OpenStreetMap, no key) for the search of places; the public one is for light use only |
| `PLACE_SEARCH_TIMEOUT` | `5s` | After it, only the known cities and districts are suggested |
| `DOCUMENT_RETENTION` | `30d` | How long the documents of a semsar are kept after the decision |

---

## 5. Starting the Project

On Windows, one command starts everything in the right order, from the root `DarBikhir/` directory:

```powershell
.\start.cmd
```

It opens Docker Desktop if needed, starts PostgreSQL, waits for Keycloak, starts the backend, then runs the app on the phone plugged in with a cable, or in Chrome when there is none. What is already running is kept. `-App web` forces Chrome and `-App none` starts the servers only.

On another system, or without the app:

```bash
docker compose up -d --wait
```

> **Keycloak used before 29 December 2026?** Its accounts were in an embedded database. `start.cmd` moves them to PostgreSQL by itself (or run `scripts/keycloak-to-postgres.ps1`): same ids, passwords and roles; everyone signs in once more. The old volume `darbikhir_darbikhir_kc_data` is only read and is kept, and a backup is written to `backups/` (never commit it: it holds password hashes and signing keys).

- **PostgreSQL** runs on `localhost:5432` with two separate databases: `darbikhir` for the application and `keycloak` for the accounts. Both are in the Docker volume `darbikhir_pg_data`.
- **Keycloak** runs on `http://localhost:8080`. On an empty database it imports `docker/keycloak/darbikhir-realm.json`, which holds the settings of the realm, without any user or secret:
  - Realm: `darbikhir`
  - Registration enabled (`registrationAllowed: true`)
  - Password reset / account recovery enabled (`resetPasswordAllowed: true`)
  - Realm roles: `USER`, `OWNER`, `SEMSAR`, `ADMIN` (default role for self-registration: `USER`)
  - Client `darbikhir-mobile`: Public client, **PKCE `S256`**, includes an `oidc-audience-mapper` adding `darbikhir-api` to the access token `aud` claim
  - Client `darbikhir-api`: Bearer-only API audience identifier
  - An existing realm is never imported again: change it in the Admin Console, and in this file for the next installation.
- **Mailpit** runs on `http://localhost:8025` and receives the password reset e-mails sent by Keycloak. Nothing is delivered to real mailboxes.
- **After a crash or a reboot**, Docker restarts these containers by itself, as soon as Docker Desktop runs. Tick **Settings -> General -> Start Docker Desktop when you sign in**.

### Keycloak troubleshooting

The app writes the technical cause of each sign-in problem in its log, on a line that starts with `SIGN_IN`. The backend writes `Keycloak does not answer` or `event=AUTH_SERVICE_UNAVAILABLE`.

| Message in the app | Meaning | What to do |
|---|---|---|
| « Impossible de joindre DarBikhir. Vérifiez votre connexion internet. » | Neither Keycloak nor the backend answers | On a phone with a cable, the tunnel is closed: use `start.cmd`, or run `scripts/phone-tunnel.ps1` when the app is started from an IDE. The cable alone is not enough, and unplugging it closes the tunnel |
| « Le service de connexion est momentanément indisponible… » | The backend answers but Keycloak does not | `docker compose ps`, then `docker compose logs keycloak` |
| « Votre session a expiré… » | Keycloak refused to renew the session | Normal after 30 minutes without use: sign in again |
| « La connexion est mal configurée… » | Wrong realm, client or address | Compare `KEYCLOAK_ISSUER` in the app with `KEYCLOAK_PUBLIC_URL` and the realm |
| « …Vérifiez la date et l’heure du téléphone… » | The clock of the phone is wrong | Set it to automatic |
| `Invalid username or password.` | Shown by the page of Keycloak itself | Wrong password; after several failures Keycloak blocks the account for a short time |

Useful checks:

```powershell
docker compose ps                                  # keycloak and postgres must be "healthy"
curl.exe http://localhost:8080/realms/darbikhir    # must answer from the computer
adb reverse --list                                 # must show 8080 and 8081 with a phone
```

- **Port 8080 or 5432 already used**: another project is running. Find it with `docker ps`, stop it, and start again.
- **Keycloak starts again and again**: `docker compose logs keycloak postgres`. Keycloak stops when PostgreSQL does not answer, and Docker tries again.
- **During an outage**, members who are signed in keep working while their token is valid (15 minutes): the backend keeps the last known public keys for one hour and still checks every token. The app then tries again by itself; no restart is needed.
- **Back up the accounts**: `docker exec darbikhir-postgres pg_dump -U darbikhir -Fc -f /tmp/keycloak.dump keycloak`, then `docker cp darbikhir-postgres:/tmp/keycloak.dump backups/`.

### Model of the assistant

The assistant needs [Ollama](https://ollama.com/download) 0.30 or later on the computer, and its model once (3.3 GB):

```powershell
ollama pull qwen3.5:4b
```

`start.cmd` starts Ollama when it is installed. The model uses about 4 GB of the graphics card. The backend loads it in the background when it starts, and it leaves the memory after 2 hours without use. The load takes a few seconds from an SSD but up to 4 minutes from a hard disk: until then, the assistant may ask to try again. Ollama stores its models in the folder of the `OLLAMA_MODELS` variable. Without Ollama, the rest of the app works and the chat says that it is unavailable.

To also run the Spring Boot backend inside Docker:

```bash
docker compose --profile full-stack up -d --build
```

In `full-stack` mode, `backend` keeps `KEYCLOAK_ISSUER_URI=http://localhost:8080/realms/darbikhir` (matching tokens issued by Keycloak) while fetching keys internally via `KEYCLOAK_JWK_SET_URI=http://keycloak:8080/realms/darbikhir/protocol/openid-connect/certs`, preserving full issuer and audience validation.

---

## 6. Creating Test Users and Assigning Roles in Keycloak

No user passwords are stored in the realm export or repository. Create test users via the **Keycloak Admin Console** (`http://localhost:8080`, sign in with `KEYCLOAK_ADMIN_USERNAME` / `KEYCLOAK_ADMIN_PASSWORD` from `.env`):

1. Switch to the **darbikhir** realm (top-left dropdown).
2. Go to **Users -> Add user**:
   - Enter username, email, first name, last name, and enable **Email verified**.
   - Click **Create**.
3. Open the **Credentials** tab -> **Set password** (toggle **Temporary** off for dev convenience).
4. Open the **Role mapping** tab -> **Assign role** -> filter by **Filter by realm roles** -> select `USER`, `OWNER`, `SEMSAR`, or `ADMIN` and click **Assign**.

Or via `kcadm.sh` inside the running `darbikhir-keycloak` container:

```bash
docker exec -it darbikhir-keycloak /opt/keycloak/bin/kcadm.sh config credentials \
  --server http://localhost:8080 --realm master --user admin --password "$KEYCLOAK_ADMIN_PASSWORD"

docker exec -it darbikhir-keycloak /opt/keycloak/bin/kcadm.sh create users -r darbikhir \
  -s username=testuser -s email=user@darbikhir.local -s firstName=Test -s lastName=User -s enabled=true -s emailVerified=true

docker exec -it darbikhir-keycloak /opt/keycloak/bin/kcadm.sh set-password -r darbikhir \
  --username testuser --new-password "<DEV_PASSWORD>"

docker exec -it darbikhir-keycloak /opt/keycloak/bin/kcadm.sh add-roles -r darbikhir \
  --uusername testuser --rolename USER
```

---

## 7. Running Spring Boot Locally (IntelliJ IDEA or Maven)

Ensure PostgreSQL and Keycloak are running (`docker compose up -d`), then:

- **IntelliJ IDEA**: Run `com.darbikhir.DarbikhirApplication`. The photos are in the `storage/` folder of the working directory; `start.cmd` uses the one at the root of the repository.
- **Maven**:

```bash
cd Darbikhir
./mvnw spring-boot:run
```

On Windows PowerShell:

```powershell
cd Darbikhir
.\mvnw.cmd spring-boot:run
```

Spring Boot starts on `http://localhost:8081` and runs the Flyway migrations in `db/migration` automatically.

---

## 8. Swagger UI & Health Endpoints

- **Swagger UI**: `http://localhost:8081/swagger-ui.html`
- **OpenAPI JSON**: `http://localhost:8081/v3/api-docs`
- **Actuator Health**: `http://localhost:8081/actuator/health`
- **Actuator Info**: `http://localhost:8081/actuator/info`

- **Mailpit** (development mailbox): `http://localhost:8025`

Click **Authorize** in Swagger UI and paste `Bearer <ACCESS_TOKEN>` (or just `<ACCESS_TOKEN>` in the `bearerAuth` dialog).

---

## 9. API Endpoints & Role Permissions

| Method | Path | Access | Description |
|---|---|---|---|
| `GET` | `/api/v1/users/me` | Authenticated (`USER`, `OWNER`, `SEMSAR`, `ADMIN`) | Validates JWT, provisions/reconciles profile in PostgreSQL, returns profile & roles |
| `PUT` | `/api/v1/users/me` | Authenticated (`ACTIVE` user) | Updates `fullName`, `phone`, `city` (cannot alter `keycloakId`, `roles`, or `status`) |
| `POST` | `/api/v1/users/me/roles/owner` | Authenticated (`ACTIVE` user) | Activates the `OWNER` role for the current user (idempotent) |
| `GET` | `/api/v1/users/{id}/public-profile` | Public | Returns non-sensitive public profile (`id`, `fullName`, `city`, `createdAt`) |
| `GET` | `/api/v1/admin/users` | `ROLE_ADMIN` only | Paginated list of platform users (`403` for `USER`, `OWNER`, `SEMSAR`) |
| `PATCH` | `/api/v1/admin/users/{id}/status` | `ROLE_ADMIN` only | Suspend (`SUSPENDED`) or reactivate (`ACTIVE`) a user account (an admin cannot suspend their own account) |

### Listings

| Method | Path | Access | Description |
|---|---|---|---|
| `GET` | `/api/v1/listings` | Public | Search: `q`, `city`, `minPrice`, `maxPrice`, `propertyType`, `rentalType`, `minBedrooms`, `furnished`, `availableOn`, `features`, `sort`, `page`, `size` |
| `GET` | `/api/v1/listings/explore` | Public | Map: offers in a circle (`lat`, `lng`, `radiusKm`) or a rectangle (`minLat`, `maxLat`, `minLng`, `maxLng`), then the closest ones around; same criteria as the search |
| `GET` | `/api/v1/listings/explore/zones` | Public | Known cities, districts and landmarks, with their offers |
| `GET` | `/api/v1/places/search` | `ACTIVE` user | Real places of Morocco by name or address (`q`, and `lat`, `lng` to prefer the close ones), with the words found nowhere (`ignoredWords`); 300 per hour |
| `GET` | `/api/v1/listings/{id}` | Public if published, otherwise its owner | Details; the exact `address` and the chosen place (`latitude`, `longitude`) are only returned to the owner |
| `GET` | `/api/v1/listings/{id}/images/{imageId}` | Same as the listing | Photo (JPEG) |
| `GET` | `/api/v1/listings/mine` | `OWNER` or `SEMSAR` | Own listings, whatever their status |
| `POST` | `/api/v1/listings` | `OWNER` or `SEMSAR` | Creates a draft; the place on the map (`latitude`, `longitude`) is required and kept to about 100 m |
| `PUT` | `/api/v1/listings/{id}` | Owner of the listing | Updates the content; same required fields as the creation |
| `POST` | `/api/v1/listings/{id}/publish` | Owner of the listing | Publishes; at least one photo is required |
| `POST` | `/api/v1/listings/{id}/archive` | Owner of the listing | Removes it from the search |
| `POST` / `DELETE` | `/api/v1/listings/{id}/images[/{imageId}]` | Owner of the listing | Adds (`multipart`, field `file`) or removes a photo |
| `GET` | `/api/v1/listings/favorites` | `ACTIVE` user | Own favorites that are still published |
| `PUT` / `DELETE` | `/api/v1/listings/{id}/favorite` | `ACTIVE` user | Adds or removes a favorite (idempotent) |

The rules are described in [`docs/design/j2-listings.md`](docs/design/j2-listings.md), and those of the map in [`docs/design/explore-map.md`](docs/design/explore-map.md).

### Community and moderation

| Method | Path | Access | Description |
|---|---|---|---|
| `GET` | `/api/v1/communities`, `/api/v1/communities/{slug}` | Public | Communities, the largest first; `q` searches |
| `GET` | `/api/v1/communities/joined` | `ACTIVE` user | Own communities |
| `POST` | `/api/v1/communities` | `ACTIVE` user | Creates a community and becomes its moderator; `409` if the name is taken |
| `PUT` | `/api/v1/communities/{slug}` | Moderator of the community | Edits the description and the rules |
| `PUT` / `DELETE` | `/api/v1/communities/{slug}/membership` | `ACTIVE` user | Joins or leaves |
| `GET` | `/api/v1/communities/{slug}/moderators` | Public | Moderators |
| `GET` | `/api/v1/communities/{slug}/posts` | Public | Posts, the pinned ones first: `sort` (`HOT`, `NEWEST` or `TOP`), `period` (`DAY`, `WEEK`, `MONTH`, `ALL`), `tag`, `page`, `size` |
| `POST` | `/api/v1/communities/{slug}/posts` | `ACTIVE` user | Writes a post, with an optional tag, link and listing |
| `GET` | `/api/v1/posts` | Public | Posts of every community; `q` searches, same orders |
| `GET` | `/api/v1/posts/home`, `/api/v1/posts/saved` | `ACTIVE` user | Posts of the joined communities, and saved posts |
| `GET` | `/api/v1/posts/{id}` | Public | One post |
| `PUT` / `DELETE` | `/api/v1/posts/{id}` | Author | Edits or deletes the post |
| `POST` / `DELETE` | `/api/v1/posts/{id}/images[/{imageId}]` | Author | Adds (`multipart`, field `file`, 6 at most) or removes a photo |
| `PUT` / `DELETE` | `/api/v1/posts/{id}/saved` | `ACTIVE` user | Saves the post, or not any more |
| `GET` | `/api/v1/posts/{id}/comments` | Public | Comments with their replies: `sort`, `page`, `size` |
| `POST` | `/api/v1/posts/{id}/comments` | `ACTIVE` user | Comments, or replies to a comment with `parentId` (ten levels) |
| `PUT` / `DELETE` | `/api/v1/comments/{id}` | Author | Edits or deletes the comment |
| `PUT` / `DELETE` | `/api/v1/posts/{id}/vote`, `/api/v1/comments/{id}/vote` | `ACTIVE` user, not the author | Votes (`UP` or `DOWN`) or cancels the vote |
| `GET` | `/api/v1/members/{id}`, `/api/v1/members/{id}/posts`, `/api/v1/members/{id}/comments` | Public | Karma and activity of a member |
| `GET` | `/api/v1/members/blocked` | `ACTIVE` user | Members that one blocked |
| `PUT` / `DELETE` | `/api/v1/members/{id}/block` | `ACTIVE` user | Blocks or unblocks a member |
| `PUT` / `DELETE` | `/api/v1/posts/{id}/pin`, `/api/v1/posts/{id}/lock` | Moderator of the community | Pins the post, closes its comments |
| `PUT` | `/api/v1/posts/{id}/removal`, `/api/v1/comments/{id}/removal` | Moderator of the community | Removes the content, with a written reason |
| `GET` / `POST` | `/api/v1/communities/{slug}/removed/{type}[/{id}/restore]` | Moderator of the community | Removed contents, and their return |
| `GET` / `POST` | `/api/v1/communities/{slug}/reports[/{id}/decision]` | Moderator of the community | Reports of the community, without the name of the reporter |
| `GET` | `/api/v1/communities/{slug}/members`, `/api/v1/communities/{slug}/bans` | Moderator of the community | Members and banned members |
| `PUT` / `DELETE` | `/api/v1/communities/{slug}/bans/{userId}` | Moderator of the community | Bans a member, or not any more |
| `PUT` / `DELETE` | `/api/v1/communities/{slug}/moderators/{userId}` | Moderator of the community | Names a moderator, or takes the role back (creator only) |
| `POST` | `/api/v1/reports` | `ACTIVE` user, not the author | Reports a post, a comment or a listing; `409` if already reported |
| `GET` | `/api/v1/admin/reports` | `ROLE_ADMIN` only | Queue of open reports |
| `POST` | `/api/v1/admin/reports/{id}/decision` | `ROLE_ADMIN` only | `DISMISS` or `HIDE`, with a written reason; `409` if already settled |
| `GET` | `/api/v1/admin/hidden-contents/{type}` | `ROLE_ADMIN` only | Hidden contents; `type` is `POST`, `COMMENT` or `LISTING` |
| `POST` | `/api/v1/admin/hidden-contents/{type}/{id}/restore` | `ROLE_ADMIN` only | Makes the content visible again and dismisses its open reports; `409` if it is not hidden |

Hidden content answers `404` to everyone except its author. A post with 50 open reports is hidden automatically until an administrator decides. Each member is limited per hour to 5 posts, 30 comments, 10 reports, 40 photos, 300 votes and 3 new communities (`429`). The administrators of the platform are moderators everywhere. The rules are described in [`docs/design/j3-community.md`](docs/design/j3-community.md) and [`docs/design/communities.md`](docs/design/communities.md).

### Conversations, offers and visits

Every route needs an `ACTIVE` account. A conversation answers `404` to everyone except its two participants, administrators included.

| Method | Path | Description |
|---|---|---|
| `GET` | `/api/v1/conversations` | Own conversations, latest activity first: `listingId`, `page`, `size` |
| `POST` | `/api/v1/conversations` | Contacts the owner of a published listing, or writes in the existing conversation |
| `GET` | `/api/v1/conversations/{id}/thread` | Messages, offers and visits; `after` returns only the messages that follow a number |
| `GET` / `POST` | `/api/v1/conversations/{id}/messages` | Reads the messages that precede a number (`before`), or sends one |
| `PUT` | `/api/v1/conversations/{id}/read` | Marks as read up to a number |
| `PUT` / `DELETE` | `/api/v1/conversations/{id}/block` | Blocks or unblocks the other participant (idempotent) |
| `POST` | `/api/v1/conversations/{id}/offers` | Proposes an offer; `409` if another one is pending |
| `POST` | `/api/v1/conversations/{id}/offers/{offerId}/accept`, `/refuse`, `/counter` | Receiver only; `409` if the offer is settled or expired |
| `POST` | `/api/v1/conversations/{id}/offers/{offerId}/cancel` | Author only: withdraws the offer |
| `POST` | `/api/v1/conversations/{id}/visits` | Proposes a date within one year |
| `POST` | `/api/v1/conversations/{id}/visits/{visitId}/confirm`, `/cancel` | The other participant confirms; both can cancel |
| `GET` | `/api/v1/notifications`, `/api/v1/notifications/unread-count` | Own notifications and unread count |
| `PUT` | `/api/v1/notifications/{id}/read`, `/api/v1/notifications/read-all` | Marks as read |

**Accepting an offer is not signing a lease.** Each member is limited per hour to 10 new conversations, 200 messages, and 20 offers or visits (`429`). The rules are described in [`docs/design/j4-deal.md`](docs/design/j4-deal.md).

### Semsar verification, professional page and prospects

| Method | Path | Access | Description |
|---|---|---|---|
| `GET` | `/api/v1/semsar-applications/mine` | `ACTIVE` user | Own open application, or the latest one |
| `POST` | `/api/v1/semsar-applications` | `ACTIVE` user | Starts an application; `409` if one is open or the member is verified |
| `POST` | `/api/v1/semsar-applications/{id}/documents?kind=` | Applicant | Adds or replaces a document (`multipart`, field `file`): `ID_FRONT`, `ID_BACK` or `PROFESSIONAL_PROOF` |
| `GET` | `/api/v1/semsar-applications/{id}/documents/{documentId}` | Applicant | Reads a document |
| `POST` | `/api/v1/semsar-applications/{id}/submit` | Applicant | Sends the three documents to the administrators |
| `DELETE` | `/api/v1/semsar-applications/{id}` | Applicant, before the decision | Deletes the application and its files |
| `GET` | `/api/v1/admin/semsar-applications` | `ROLE_ADMIN` only | Applications by `status` (`PENDING` by default) |
| `GET` | `/api/v1/admin/semsar-applications/{id}/documents/{documentId}` | `ROLE_ADMIN` only | Reads a document; each reading is audited |
| `POST` | `/api/v1/admin/semsar-applications/{id}/decision` | `ROLE_ADMIN` only | Approves, or refuses with a reason; `409` if already settled |
| `POST` | `/api/v1/admin/semsar-applications/{id}/revocation` | `ROLE_ADMIN` only | Withdraws an approval, with a reason |
| `GET` | `/api/v1/semsars/{userId}` | Public | Page of a verified and active semsar, without contact details |
| `GET` / `PUT` | `/api/v1/semsars/me` | `SEMSAR` | Own professional profile |
| `GET` / `POST` | `/api/v1/crm/prospects` | `SEMSAR` | Own prospects by `stage`, or a new one |
| `PUT` / `DELETE` | `/api/v1/crm/prospects/{id}`, `PUT` `/api/v1/crm/prospects/{id}/stage` | `SEMSAR` | Changes, deletes or moves one's own prospect |
| `GET` | `/api/v1/crm/dashboard` | `SEMSAR` | Prospects per stage and published listings |

Documents are PDF, JPEG or PNG files of 5 MB at most, stored apart from the photos and deleted 30 days after the decision. **Use fake documents only**: the obligations of Moroccan Law 09-08 are still to be confirmed. The badge says which documents were checked; it is not a guarantee. The rules are described in [`docs/design/j5-pro.md`](docs/design/j5-pro.md).

### Assistant

| Method | Path | Access | Description |
|---|---|---|---|
| `POST` | `/api/v1/chat/messages` | `ACTIVE` user | Asks the assistant (`conversationId` or nothing for a new conversation, `text` of 500 characters, `suggested`); answers with server-sent events (`started`, `working`, `text`, `listings`, `map`, `places`, `communities`, `screen`, `suggestions`, `confirmation`, `failed`, `finished`) |
| `POST` | `/api/v1/chat/conversations/{id}/confirmations/{confirmationId}` | Member of the conversation | Accepts or refuses a favorite or a message to an owner (`accepted`, corrected `message`); nothing is done before this call, which works once |
| `DELETE` | `/api/v1/chat/conversations/{id}` | Member of the conversation | Forgets the conversation |

The model runs on this computer with [Ollama](https://ollama.com): no key, no cost, and no message leaves the machine. Conversations stay in memory for one hour and are neither stored nor logged. Each member is limited to 40 messages per hour (`429`), the backend answers `503` when the assistant is turned off, and the rules are in `docs/design/chatbot.md`.

### DarAI natural-language search

| Method | Path | Access | Description |
|---|---|---|---|
| `POST` | `/api/v1/ai/search` | `ACTIVE` user | Parses French, Darija or English queries into validated J2 search criteria (`LLM` or `RULE_BASED` fallback), returns understood filters (`criteria`), the words ignored because no listing matched them (`ignoredWords`) and matching published listings |

Each member is limited to 30 DarAI searches per hour (`429`). User query sentences are never logged, and adversarial instructions inside the query cannot access drafts, hidden listings or other tables. The rules are described in [`docs/design/j6-ai.md`](docs/design/j6-ai.md).

**Suspended accounts** are blocked on every protected route (`403`, `error: ACCOUNT_SUSPENDED`), including admin routes, even if their token is still valid. Only `GET /api/v1/users/me` stays available, so the app can display the status.

**Where roles come from**: the backend merges the roles of the Keycloak token with the business roles stored in `user_granted_roles` (`V2__user_granted_roles.sql`). `OWNER` is self-service through the endpoint above. `SEMSAR` is granted when an administrator approves the documents, and removed when the approval is withdrawn; given in Keycloak only, it opens the professional space without the badge. `ADMIN` can only be assigned in Keycloak and is never read from the database.

---

## 10. Testing Authentication with `curl`

1. Obtain an access token for a test user created in Keycloak:

```bash
TOKEN=$(curl -s -X POST "http://localhost:8080/realms/darbikhir/protocol/openid-connect/token" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "client_id=darbikhir-mobile" \
  -d "grant_type=password" \
  -d "username=testuser" \
  -d "password=<DEV_PASSWORD>" | jq -r '.access_token')
```

2. Call `/api/v1/users/me` without a token (expects `401`):

```bash
curl -i http://localhost:8081/api/v1/users/me
```

3. Call `/api/v1/users/me` with the token (expects `200` and persists the user in PostgreSQL):

```bash
curl -i http://localhost:8081/api/v1/users/me \
  -H "Authorization: Bearer $TOKEN"
```

4. Call `/api/v1/admin/users` as a `USER` (expects `403`):

```bash
curl -i http://localhost:8081/api/v1/admin/users \
  -H "Authorization: Bearer $TOKEN"
```

---

## 11. Flutter Integration Contract (Authorization Code + PKCE S256)

Flutter must authenticate directly with Keycloak using **Authorization Code Flow + PKCE (`S256`)** (for example via `flutter_appauth` or `openid_client`). Never store a client secret in Flutter.

### OIDC Client Settings
- **Issuer**: `http://localhost:8080/realms/darbikhir` (or matching host URL)
- **Discovery URL**: `<ISSUER>/.well-known/openid-configuration`
- **Client ID**: `darbikhir-mobile`
- **Redirect URI**: `com.darbikhir.app://login-callback`
- **Post-Logout Redirect URI**: `com.darbikhir.app://logout-callback`
- **Scopes**: `openid`, `profile`, `email`
- **Code Challenge Method**: `S256`
- **Mobile URL Scheme Registration**: `DarBikhir-front/android/app/build.gradle.kts` (`appAuthRedirectScheme = "com.darbikhir.app"`) and `DarBikhir-front/ios/Runner/Info.plist` (`CFBundleURLTypes` with `com.darbikhir.app`).
- **Flutter Web Support**: `WebAuthService` (`auth_service_web.dart` + `pkce_utils.dart`) implements Authorization Code + PKCE `S256` in browser dev builds (e.g., `flutter run -d edge --web-port=5000 --dart-define=API_BASE_URL=http://localhost:8081`).

### Base URLs by Environment

| Environment | Backend Base URL | Keycloak Base URL | Notes |
|---|---|---|---|
| **Local Desktop / Web** | `http://localhost:8081` | `http://localhost:8080` | Works directly |
| **Android Emulator** | `http://10.0.2.2:8081` | `http://10.0.2.2:8080` | Add `10.0.2.2` port-forwarding (`adb reverse tcp:8080 tcp:8080` & `adb reverse tcp:8081 tcp:8081`) so the emulator can use `http://localhost:8080` and match Keycloak's `iss=http://localhost:8080/realms/darbikhir` |
| **Physical Android Device** | `http://<LAN_IP>:8081` | `http://<LAN_IP>:8080` | Set `KEYCLOAK_PUBLIC_URL=http://<LAN_IP>:8080` and `KEYCLOAK_ISSUER_URI=http://<LAN_IP>:8080/realms/darbikhir` (or use a cable: `start.cmd` opens the `adb reverse` tunnel) |
| **Docker Network** | `http://backend:8081` | `http://keycloak:8080` | Backend keeps `KEYCLOAK_ISSUER_URI=http://localhost:8080/realms/darbikhir` and uses `KEYCLOAK_JWK_SET_URI=http://keycloak:8080/realms/darbikhir/protocol/openid-connect/certs` |

### Map

The app opens on a map of the offers. It needs no key.

| `--dart-define` | Default | Description |
|---|---|---|
| `MAP_TILE_URL` | `tile.openstreetmap.org` | Address of the map images, with `{z}`, `{x}`, `{y}` and optionally `{s}` and `{r}` |
| `MAP_TILE_SOFTEN` | `true` | Calms the colors of the standard images; set it to `false` for a server with its own clean style |
| `MAP_ATTRIBUTION` | `© Contributeurs OpenStreetMap` | Credits, always visible on the map |
| `ROUTE_URL` | `routing.openstreetmap.de` | Address of an OSRM route server, where `{mode}` becomes `car` or `foot` |
| `ROUTE_ATTRIBUTION` | `OSRM · FOSSGIS` | Credits, shown with each route |

The OpenStreetMap server is run by volunteers and only accepts light use: choose another one before opening to the public. The places come from OpenStreetMap (ODbL). The app asks for the position of the phone while it is open; refusing it is fine.

### Shared links

A shared post is copied as a link to the web version of the app. Its address is `http://localhost:5000` by default; give the public one with `--dart-define=WEB_APP_URL=https://...`.

### Calling the Backend from Flutter

```http
GET /api/v1/users/me HTTP/1.1
Authorization: Bearer <ACCESS_TOKEN>
Accept: application/json
```

Example `200 OK` response:

```json
{
  "id": "3fa85f64-5717-4562-b3fc-2c963f66afa6",
  "keycloakId": "a1b2c3d4-...",
  "fullName": "Amina El Fassi",
  "email": "amina@darbikhir.ma",
  "phone": null,
  "city": null,
  "status": "ACTIVE",
  "roles": ["USER"],
  "createdAt": "2026-12-03T21:50:00Z",
  "updatedAt": "2026-12-03T21:50:00Z"
}
```

---

## 12. Running Automated Tests

```powershell
cd Darbikhir
.\mvnw.cmd test
```

The test suite uses `application-test.yml` (H2 in PostgreSQL mode + Flyway migrations + Hibernate `ddl-auto: validate`) and real RSA-signed JWTs (`TestJwtSupport`) enforcing signature, issuer, expiration, not-before, and audience validation.

---

## 13. Production Hardening Notes (Dev vs. Prod)

The repository keeps local development ergonomic while isolating debug-only settings:

- **HTTPS enforcement**: `AppConfig.validate()` rejects non-`https://` Keycloak/API URLs in Flutter release builds (`kReleaseMode`), and Android cleartext HTTP (`localhost`, `127.0.0.1`, `10.0.2.2`) is restricted to `DarBikhir-front/android/app/src/debug/res/xml/network_security_config.xml`.
- **Keycloak realm hardening before production** (`docker/keycloak/darbikhir-realm.json`):
  - Set `directAccessGrantsEnabled: false` on `darbikhir-mobile` (disable dev password grant; keep only Authorization Code + PKCE).
  - Remove wildcard/local redirect URIs (`com.darbikhir.app://*`, `http://localhost:*`, `http://127.0.0.1:*`) and keep only exact app scheme URIs (`com.darbikhir.app://login-callback` and `com.darbikhir.app://logout-callback`).
  - Set `sslRequired: "all"` and set `KEYCLOAK_PUBLIC_URL` to the production address over HTTPS.
- **CORS**: Set `CORS_ALLOWED_ORIGINS` to explicit trusted origins only.
