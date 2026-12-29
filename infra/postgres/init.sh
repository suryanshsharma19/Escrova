#!/usr/bin/env bash
set -euo pipefail

# Executed automatically by postgres:16 on FIRST boot only (when pgdata is empty).
# Creates one least-privilege role + isolated database per service using env vars from .env.

provision_service_db() {
  local db_name="$1"
  local role_name="$2"
  local role_password="$3"

  psql -v ON_ERROR_STOP=1 \
       --username "$POSTGRES_USER" \
       --dbname "$POSTGRES_DB" \
       -v db_name="$db_name" \
       -v role_name="$role_name" \
       -v role_password="$role_password" <<'EOSQL'
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'role_name', :'role_password')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = :'role_name')\gexec

SELECT format('CREATE DATABASE %I OWNER %I', :'db_name', :'role_name')
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'db_name')\gexec

SELECT format('REVOKE CONNECT ON DATABASE %I FROM PUBLIC', :'db_name')\gexec
EOSQL
}

provision_service_db "${USERS_DB:-users_db}"             "${USERS_DB_USER:-user_svc}"             "$USERS_DB_PASSWORD"
provision_service_db "${MARKETPLACE_DB:-marketplace_db}" "${MARKETPLACE_DB_USER:-marketplace_svc}" "$MARKETPLACE_DB_PASSWORD"
provision_service_db "${CHAT_DB:-chat_db}"               "${CHAT_DB_USER:-chat_svc}"               "$CHAT_DB_PASSWORD"
provision_service_db "${LOGS_DB:-logs_db}"               "${LOGS_DB_USER:-logging_svc}"            "$LOGS_DB_PASSWORD"
