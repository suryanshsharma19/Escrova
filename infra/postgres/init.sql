-- Reference SQL for manual local PostgreSQL setup (no real passwords stored here).
-- Docker Compose mounts infra/postgres/init.sh instead so passwords come from .env.

-- 1. Create isolated roles (replace placeholders before running)
CREATE ROLE user_svc        LOGIN PASSWORD '<USERS_DB_PASSWORD>';
CREATE ROLE marketplace_svc LOGIN PASSWORD '<MARKETPLACE_DB_PASSWORD>';
CREATE ROLE chat_svc        LOGIN PASSWORD '<CHAT_DB_PASSWORD>';
CREATE ROLE logging_svc     LOGIN PASSWORD '<LOGS_DB_PASSWORD>';

-- 2. Create one database per service
CREATE DATABASE users_db       OWNER user_svc;
CREATE DATABASE marketplace_db OWNER marketplace_svc;
CREATE DATABASE chat_db        OWNER chat_svc;
CREATE DATABASE logs_db        OWNER logging_svc;

-- 3. Enforce strict isolation between services
REVOKE CONNECT ON DATABASE users_db       FROM PUBLIC;
REVOKE CONNECT ON DATABASE marketplace_db FROM PUBLIC;
REVOKE CONNECT ON DATABASE chat_db        FROM PUBLIC;
REVOKE CONNECT ON DATABASE logs_db        FROM PUBLIC;
