# Escrova

Freelance escrow marketplace built with a hybrid **Java (Spring Boot) + .NET (ASP.NET Core)** microservices backend and a **React + Vite** frontend.

## Architecture

| Service | Tech | Port | Database | Responsibility |
|---|---|---|---|---|
| `api-gateway` | Java 21, Spring Cloud Gateway (WebFlux) | `8080` | — | Routing, JWT check, `X-User-Id` / `X-User-Role` / `X-Correlation-Id` headers |
| `user-service` | Java 21, Spring Boot | `8081` | `users_db` | Register, login, JWT issue, user profiles |
| `marketplace-service` | Java 21, Spring Boot | `8082` | `marketplace_db` | Jobs, proposals, contracts, milestones, payments & ledger |
| `chat-service` | .NET, ASP.NET Core + SignalR | `8084` | `chat_db` | Realtime chat (`/ws`), notifications |
| `logging-service` | .NET, ASP.NET Core minimal API | `8085` | `logs_db` | Internal log/audit collector (`/internal/logs`) & admin query API |

```text
Browser ──► Nginx ──► api-gateway:8080 ──► user / marketplace / chat (REST) / logging (admin)
                 └──► chat-service:8084 (/ws SignalR, gateway bypass)

user, marketplace, chat ──(async HTTP POST)──► logging-service:8085/internal/logs
```

## Quick Start

### 1. Environment variables

Copy `.env.example` to `.env` (already created locally, gitignored) and fill in your values:

- `POSTGRES_PASSWORD` (and matching `DB_PASSWORD`)
- `JWT_SECRET` (same across `api-gateway`, `user-service`, `chat-service`, `logging-service`; 32+ chars)
- `INTERNAL_LOG_KEY` (same across all services calling/serving `/internal/logs`)
- `RAZORPAY_KEY_ID` & `RAZORPAY_KEY_SECRET` (test mode)

### 2. PostgreSQL databases

The hybrid architecture uses 4 isolated databases (`users_db`, `marketplace_db`, `chat_db`, `logs_db`) owned by role `escrova`.

- **Docker Postgres:** `infra/postgres/init.sql` creates all 4 databases automatically on first boot.
- **Local Postgres:** Run `psql -U postgres` and create the databases owned by `escrova` if not already created.

> If running Docker Postgres while a local PostgreSQL instance is already bound to `5432`, set `POSTGRES_HOST_PORT=5433` in `.env`.

### 3. Run with Docker Compose (after writing service code)

```bash
# Start only PostgreSQL
docker compose up -d postgres

# Build & start all backend services
docker compose up --build

# Include Nginx reverse proxy (after frontend/dist is built)
docker compose --profile proxy up --build
```

## Health Endpoints

- Gateway: `http://localhost:8080/actuator/health`
- User Service: `http://localhost:8081/actuator/health`
- Marketplace Service: `http://localhost:8082/actuator/health`
- Chat Service: `http://localhost:8084/health`
- Logging Service: `http://localhost:8085/health`

## Docs

See [docs/](docs/) for SRS, architecture, API reference, ER diagrams, and database schema documentation.
