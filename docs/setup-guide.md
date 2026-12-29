# Setup Guide (Local Development)

Goal: from a clean machine to a running system in under 15 minutes.

> This guide describes the intended repository layout and commands. Update it whenever a script, port or variable changes.

## 1. Prerequisites

| Tool | Version | Check |
|---|---|---|
| JDK | 21 (LTS) | `java -version` |
| Maven | 3.9+ | `mvn -v` |
| Node.js | current LTS | `node -v` |
| Docker Desktop (or Docker Engine + Compose v2) | recent | `docker compose version` |
| Git | any recent | `git --version` |
| Razorpay account | test mode | dashboard keys |
| ngrok or Cloudflare Tunnel | optional | for webhook testing |

Hardware: 8 GB RAM recommended (several JVMs plus Docker).

## 2. Get the Code
```bash
git clone https://github.com/<your-org>/escrowhire.git
cd escrowhire
```

## 3. Razorpay Test Setup
1. Sign up at Razorpay and switch the dashboard to **Test Mode**.
2. Settings → API Keys → generate keys. Note `Key Id` and `Key Secret`.
3. Settings → Webhooks → add a webhook (after step 6 gives you a public URL):
   - URL: `https://<public-host>/api/v1/webhooks/razorpay`
   - Secret: choose a random string (this becomes `RAZORPAY_WEBHOOK_SECRET`)
   - Events: `payment.captured`, `order.paid`, `payment.failed`, `refund.processed`, `refund.failed`

## 4. Environment Variables
```bash
cp .env.example .env
```
Fill in at least:
```
JWT_SECRET=<32+ random characters>
DB_PASSWORD_USER=<...>  DB_PASSWORD_CORE=<...>  DB_PASSWORD_PAYMENT=<...>  DB_PASSWORD_CHAT=<...>
RABBITMQ_USER=escrow    RABBITMQ_PASSWORD=<...>
RAZORPAY_KEY_ID=rzp_test_xxxxxxxx
RAZORPAY_KEY_SECRET=<...>
RAZORPAY_WEBHOOK_SECRET=<...>
PLATFORM_FEE_BPS=1000
FRONTEND_ORIGIN=http://localhost:5173
```
Generate a secret quickly: `openssl rand -base64 48`.

## 5. Run Option A: Everything in Docker (simplest)
```bash
docker compose up --build
```
| URL | What |
|---|---|
| http://localhost | Web app (through Nginx) |
| http://localhost:8080 | API gateway |
| http://localhost:8081/swagger-ui.html … 8084 | Per-service API docs (dev profile) |
| http://localhost:15672 | RabbitMQ management (dev only) |

Stop: `Ctrl+C` then `docker compose down` (add `-v` to wipe database volumes).

## 6. Run Option B: Infra in Docker, services from the IDE (best for development)
```bash
docker compose -f docker-compose.dev.yml up -d      # PostgreSQL + RabbitMQ only
```
Start each service from the IDE (or `mvn -pl <module> spring-boot:run`) with `SPRING_PROFILES_ACTIVE=dev`:

| Service | Port |
|---|---|
| api-gateway | 8080 |
| user-service | 8081 |
| core-service | 8082 |
| payment-service | 8083 |
| chat-service | 8084 |

Frontend:
```bash
cd frontend
npm install
npm run dev          # http://localhost:5173
```

## 7. Exposing the Webhook Locally
```bash
ngrok http 8080
# copy the https URL into the Razorpay webhook settings
```
Free tunnel URLs change on restart; update the Razorpay webhook URL when they do.

## 8. Seed Data
With the `dev` profile, a seeder creates demo users, jobs and a contract in each state (see the README for credentials). Reset with `docker compose down -v` and restart.

## 9. Database Access
| Item | Value |
|---|---|
| Host / port | `localhost:5432` |
| Databases/schemas | `users_db`, `core_db`, `payment_db`, `chat_db` |
| Migrations | Flyway runs automatically at service start (`src/main/resources/db/migration`) |

Never change the schema by hand. Add a new migration file `V<n>__description.sql`.

## 10. Verify the Setup (smoke test)
1. Open the app, register a client and a freelancer (two browsers or one normal plus one private window).
2. Client posts a job; freelancer sends a proposal; client hires.
3. Client pays with the Razorpay test card (see the [user guide](user-guide.md#7-testing-payments)).
4. Contract shows **ACTIVE** without a page refresh (this proves the webhook and real-time path).

## 11. Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Payment succeeds but contract stays `PENDING_FUNDING` | Webhook not reaching the server or wrong secret | Check the tunnel URL in the Razorpay dashboard, the webhook secret, and `payment-service` logs for signature errors |
| `Connection refused` to RabbitMQ | Broker not up yet | `docker compose ps`; wait for the healthy state; check credentials |
| Flyway checksum error | An applied migration was edited | Restore the original file and add a new migration; for local DBs only, `docker compose down -v` |
| Chat connects then drops (Docker/Nginx) | Missing WebSocket upgrade headers | Check `proxy_set_header Upgrade` and `Connection` in `infra/nginx/nginx.conf` |
| CORS errors in browser | `FRONTEND_ORIGIN` mismatch | Match the exact origin, including port |
| `401` everywhere after some time | Expired access token | Frontend should refresh automatically; check the refresh flow |
| Out-of-memory / slow startup | Too many JVMs | Set `JAVA_OPTS=-Xmx256m` per service; close other apps |
| Testcontainers tests fail | Docker not running | Start Docker; check `DOCKER_HOST` |
