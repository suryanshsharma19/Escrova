# EscrowHire

> A freelance marketplace with **milestone-based escrow**, real-time chat and Razorpay payments, built as a microservices system with Spring Boot and React.

![status](https://img.shields.io/badge/status-in%20development-orange) ![java](https://img.shields.io/badge/Java-21-blue) ![spring](https://img.shields.io/badge/Spring%20Boot-3.x-green) ![react](https://img.shields.io/badge/React-TypeScript-61dafb)

---

## Table of Contents
1. [What is EscrowHire?](#1-what-is-escrowhire)
2. [Key Features](#2-key-features)
3. [How the Money Flows](#3-how-the-money-flows)
4. [Architecture at a Glance](#4-architecture-at-a-glance)
5. [Tech Stack](#5-tech-stack)
6. [Getting Started](#6-getting-started)
7. [Configuration](#7-configuration)
8. [Project Structure](#8-project-structure)
9. [Documentation Index](#9-documentation-index)
10. [Testing](#10-testing)
11. [Known Limitations](#11-known-limitations)
12. [Roadmap](#12-roadmap)
13. [Team & License](#13-team--license)

---

## 1. What is EscrowHire?
Clients and freelancers often do not trust each other: clients fear paying for work that never arrives, and freelancers fear delivering work


and never being paid. EscrowHire solves this by **holding the client's payment in escrow** and **releasing it milestone by milestone** as the client approves the delivered work.

## 2. Key Features
- **Roles:** Client, Freelancer, Admin (JWT authentication).
- **Jobs and proposals:** post jobs, send proposals, hire.
- **Contracts with milestones:** deliverables, acceptance criteria, amounts, due dates.
- **Escrow payments:** the full amount is funded up front via Razorpay Checkout; funding is confirmed only by a **verified webhook**.
- **Milestone workflow:** submit, approve, request changes (up to 3 rounds), or dispute.
- **Automatic release:** approval releases funds to the freelancer's wallet, minus a platform fee.
- **Refunds:** unreleased escrow is returned through the Razorpay Refund API.
- **Real-time:** per-contract chat and live notifications (WebSocket/STOMP).
- **Dispute resolution:** admin can release, refund or split.
- **Audit trail:** append-only financial ledger and a contract activity timeline.

## 3. How the Money Flows

```
Client pays ₹20,000 ──► Razorpay ──► Platform account
                                   │
                          Ledger: ESCROW(contract) +20,000
                                   │
        Milestone 1 approved (₹10,000, 10% fee)
                                   ├─► Freelancer wallet +9,000
                                   └─► Platform revenue  +1,000
                                   │
        Milestone 2 cancelled ─────► Refund ₹10,000 to the client
```

Every movement is a set of ledger rows summing to zero; balances are derived, never edited. See [docs/architecture.md §7 and §9](docs/architecture.md).

## 4. Architecture at a Glance

```
React SPA ──► Nginx ──► API Gateway ──┬─► user-service     (auth, profiles)
                                      ├─► core-service     (jobs, contracts, milestones, disputes)
                                      ├─► payment-service  (Razorpay, ledger, wallet, refunds)
                                      └─► chat-service     (WebSocket chat, notifications)
                         RabbitMQ events between services · PostgreSQL schema per service
```

Full detail: [docs/architecture.md](docs/architecture.md).

## 5. Tech Stack

| Layer | Technology |
|---|---|
| Backend | Java 21, Spring Boot 3.x, Spring Data JPA/Hibernate, Spring Security (JWT), Spring Cloud Gateway, Spring AMQP, Spring WebSocket |
| Frontend | React, TypeScript, Vite, TanStack Query, React Router, Tailwind CSS, STOMP.js |
| Data | PostgreSQL 16, Flyway |
| Messaging | RabbitMQ |
| Payments | Razorpay (test mode) |
| DevOps | Docker, Docker Compose, Nginx, GitHub Actions |
| Quality | JUnit 5, Mockito, Testcontainers, k6, JaCoCo |

## 6. Getting Started

**Prerequisites:** JDK 21, Maven 3.9+, Node.js (LTS), Docker Desktop, Git, and a free Razorpay account (test mode keys).

```bash
# 1. Clone
git clone https://github.com/<your-org>/escrowhire.git
cd escrowhire

# 2. Configure
cp .env.example .env        # then fill in the Razorpay test keys and secrets

# 3. Start everything
docker compose up --build

# 4. Open
# App:             http://localhost
# API gateway:     http://localhost:8080
# RabbitMQ admin:  http://localhost:15672 (dev only)
```

Detailed instructions, IDE-based development and troubleshooting: [docs/setup-guide.md](docs/setup-guide.md).

**Demo accounts (seed data, `dev` profile only)**

| Role | Email | Password |
|---|---|---|
| Admin | admin@escrowhire.test | `Admin@123` |
| Client | client1@escrowhire.test | `Client@123` |
| Freelancer | freelancer1@escrowhire.test | `Freelancer@123` |

> These are development credentials. Never use them in a real deployment.

**Razorpay test payment details** are listed in the [user guide](docs/user-guide.md#7-testing-payments).

## 7. Configuration
All configuration is through environment variables (see `.env.example`).

| Variable | Description |
|---|---|
| `JWT_SECRET` | Signing secret for access tokens (32+ random characters) |
| `DB_PASSWORD_*` | One password per service database user |
| `RABBITMQ_USER` / `RABBITMQ_PASSWORD` | Broker credentials |
| `RAZORPAY_KEY_ID` / `RAZORPAY_KEY_SECRET` | Razorpay **test** API keys |
| `RAZORPAY_WEBHOOK_SECRET` | Secret configured on the Razorpay webhook |
| `PLATFORM_FEE_BPS` | Platform fee in basis points (default 1000 = 10%) |
| `FRONTEND_ORIGIN` | Allowed CORS origin |

Never commit `.env`.

## 8. Project Structure
```
escrowhire/
├── backend/        api-gateway, user-service, core-service, payment-service, chat-service, common
├── frontend/       React + TypeScript SPA
├── infra/          nginx, rabbitmq definitions, postgres init
├── docs/           architecture, SRS, API reference, guides, ADRs
├── load-tests/     k6 scripts
└── .github/        CI/CD workflows
```

## 9. Documentation Index

| Document | Purpose |
|---|---|
| [docs/SRS.md](docs/SRS.md) | Software Requirements Specification |
| [docs/architecture.md](docs/architecture.md) | Architecture, data model, payment design, plan |
| [docs/api-reference.md](docs/api-reference.md) | REST and WebSocket API reference |
| [docs/setup-guide.md](docs/setup-guide.md) | Local development setup |
| [docs/deployment-guide.md](docs/deployment-guide.md) | Deploying with Docker Compose and Nginx |
| [docs/user-guide.md](docs/user-guide.md) | How to use the application, by role |
| [docs/testing-guide.md](docs/testing-guide.md) | Test strategy, how to run tests, concurrency proofs |
| [CONTRIBUTING.md](CONTRIBUTING.md) | Git workflow, code standards, definition of done |
| [docs/adr/](docs/adr/) | Architecture decision records |

## 10. Testing
```bash
cd backend && mvn verify          # unit + integration tests (Testcontainers; Docker required)
cd frontend && npm test           # frontend tests
k6 run load-tests/read-endpoints.js
```
See [docs/testing-guide.md](docs/testing-guide.md).

## 11. Known Limitations
- **Payouts are simulated.** Deposits and refunds use the real Razorpay test API; freelancer withdrawals are recorded in an in-app wallet only, because real payouts require regulated business onboarding.
- **Test mode only.** No real money is handled.
- Escrow is modelled in software for an **academic project**; operating a real escrow service is a regulated activity.
- INR only; no tax invoicing or KYC.
- Chat runs on a single instance (a broker relay is needed to scale it horizontally).

## 12. Roadmap
- [ ] Real payouts via Razorpay Route/RazorpayX
- [ ] File upload with MinIO/S3
- [ ] Email notifications
- [ ] Ratings and reviews
- [ ] Multi-instance chat via a STOMP broker relay

## 13. Team & License
Built by a two-person team as a full-stack microservices project.
License: MIT (replace if your institution requires otherwise).
