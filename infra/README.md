# DarBikhir Infrastructure Overview

Local infrastructure definitions are hosted at the repository root and under `docker/`:

- `../docker-compose.yml` — Local PostgreSQL 16 (`darbikhir-postgres`) and Keycloak 26.3 (`darbikhir-keycloak` with `--import-realm`), plus optional containerized backend profile (`--profile full-stack`).
- `../docker/keycloak/darbikhir-realm.json` — Declarative `darbikhir` realm configuration (`darbikhir-mobile` PKCE `S256`, `darbikhir-api` bearer-only client, Audience Mapper, and `USER`/`OWNER`/`SEMSAR`/`ADMIN` roles).
- `../Darbikhir/Dockerfile` — Multi-stage container build for the Spring Boot 4.2 / Java 21 backend.
- `../.env.example` — Template of environment variables (copy to `.env`; never commit real credentials).
