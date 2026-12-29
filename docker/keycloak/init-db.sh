#!/bin/sh
# Creates the user and the database of Keycloak in the PostgreSQL server of the project.
# Safe to run at each start: it never changes a database that already exists.
set -eu

psql -v ON_ERROR_STOP=1 -q -d postgres \
  -v kc_db="$KC_DB_NAME" -v kc_user="$KC_DB_USERNAME" -v kc_password="$KC_DB_PASSWORD" <<'SQL'
SELECT format('CREATE ROLE %I LOGIN', :'kc_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'kc_user') \gexec
SELECT format('ALTER ROLE %I PASSWORD %L', :'kc_user', :'kc_password') \gexec
SELECT format('CREATE DATABASE %I OWNER %I', :'kc_db', :'kc_user')
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'kc_db') \gexec
SELECT format('REVOKE CONNECT ON DATABASE %I FROM PUBLIC', :'kc_db') \gexec
SQL
echo "Keycloak database ready"
