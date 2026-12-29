# EscrowHire: Pre-Project Preparation & Architecture Blueprint

| | |
|---|---|
| **Project** | EscrowHire, a freelance marketplace with milestone-based escrow |
| **Document version** | 1.0 (draft for team approval) |
| **Date** | 3 December 2026 |
| **Team** | 2 developers |
| **Duration** | 4 weeks (about 28 calendar days) |
| **Stack** | Java, Spring Boot, JPA/Hibernate, microservices, PostgreSQL, RabbitMQ, React |

---

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Stakeholders & Roles](#2-stakeholders--roles)
3. [Requirements](#3-requirements)
4. [Key Use Cases](#4-key-use-cases)
5. [System Architecture](#5-system-architecture)
6. [Domain Model & State Machines](#6-domain-model--state-machines)
7. [Database Design](#7-database-design)
8. [API Design](#8-api-design)
9. [Payment & Escrow Design](#9-payment--escrow-design)
10. [Concurrency & Consistency Strategy](#10-concurrency--consistency-strategy)
11. [Security Design](#11-security-design)
12. [Technology Stack](#12-technology-stack)
13. [Repository & Code Structure](#13-repository--code-structure)
14. [Development Environment & Engineering Standards](#14-development-environment--engineering-standards)
15. [Testing Strategy](#15-testing-strategy)
16. [Deployment & CI/CD](#16-deployment--cicd)
17. [Observability](#17-observability)
18. [Risk Register](#18-risk-register)
19. [4-Week Delivery Plan](#19-4-week-delivery-plan)
20. [Deliverables Checklist](#20-deliverables-checklist)
21. [Demo & Viva Preparation](#21-demo--viva-preparation)
22. [Architecture Decision Records](#22-architecture-decision-records)
23. [Glossary](#23-glossary)

---

## 1. Project Overview

### 1.1 Problem Statement
In online freelancing, trust is the central problem. Clients fear paying upfront for work that is never delivered. Freelancers fear delivering work and never being paid. Both sides need a neutral party that holds the money until agreed work is accepted.

### 1.2 Solution Summary
EscrowHire is a web platform where:
1. A **client** posts a job; **freelancers** submit proposals; the client hires one.
2. A **contract** is created with defined **milestones**, each with a deliverable, acceptance criteria and an amount.
3. The client **funds the full contract amount into escrow** through Razorpay.
4. The freelancer **submits work** per milestone. The client **approves, requests changes, or raises a dispute**.
5. On approval, the platform **releases that milestone's money** to the freelancer's in-app wallet (minus a platform fee). Unreleased money can be **refunded** to the client.
6. Both parties **chat in real time** and receive **live notifications**. An **admin** resolves disputes.

### 1.3 Objectives

**Product objectives**
- Provide a safe, auditable payment flow between two parties who do not trust each other.
- Make progress visible to both sides in real time.

**Technical / learning objectives**
- Design and implement a microservices system with clear service boundaries.
- Implement payment-gateway integration correctly (orders, webhooks, signature verification, refunds).
- Implement an append-only financial ledger with idempotent operations.
- Implement event-driven communication and real-time messaging.
- Practise professional engineering: documentation, testing, CI/CD, containerised deployment.

### 1.4 Scope

| In scope (this project) | Out of scope (explicitly) |
|---|---|
| Role-based auth (Client, Freelancer, Admin) | Real money payouts to freelancer bank accounts (simulated; see §9.6) |
| Jobs, proposals, hiring | Identity/KYC verification of users |
| Contracts with milestones and submissions | Video calls (may embed a third-party link later) |
| Razorpay deposits and refunds (test mode) | Multi-currency (INR only) |
| Escrow ledger, wallet, platform fee | Tax/GST invoicing |
| Real-time chat and notifications | Mobile app |
| Admin dispute resolution | AI-based matching or recommendations |
| Dockerised deployment | Kubernetes / multi-region deployment |

### 1.5 Assumptions & Constraints
- Razorpay **test mode** only. No live money is handled.
- Holding third-party funds commercially is a regulated activity. This project is **academic and demonstrative**, and the documentation must say so.
- Team of 2, one month, no dedicated DevOps or QA.
- All amounts are stored as integers in **paise** (₹1 = 100 paise) to avoid floating-point errors.
- A single PostgreSQL server hosts one logical database (schema) per service.
- Services are not exposed publicly except through the API gateway.

### 1.6 Success Criteria
1. A complete end-to-end flow works on a deployed (or Docker Compose) environment: post job → hire → fund → submit → approve → release.
2. Ledger integrity holds: for every contract, the sum of ledger rows reconciles and escrow never goes negative, including under concurrent requests.
3. Duplicate webhooks and double-clicks never cause duplicate money movement (proved by automated tests).
4. Real-time chat and notifications work between two browsers.
5. Documentation, API docs and a demo script are complete.

---

## 2. Stakeholders & Roles

| Role | Description |
|---|---|
| **Client** | Posts jobs, hires freelancers, funds escrow, approves or rejects work |
| **Freelancer** | Browses jobs, sends proposals, delivers milestones, receives payment into wallet |
| **Admin** | Monitors the platform, resolves disputes, views ledger and reports |
| **Razorpay (external system)** | Collects payments, sends webhooks, processes refunds |

### Permission Matrix

| Action | Client | Freelancer | Admin |
|---|:--:|:--:|:--:|
| Register / login | ✔ | ✔ | ✔ |
| Post / edit own job | ✔ | | |
| Browse open jobs | ✔ | ✔ | ✔ |
| Send proposal | | ✔ | |
| Accept proposal (hire) | ✔ (own job) | | |
| Fund contract | ✔ (own contract) | | |
| Submit milestone work | | ✔ (own contract) | |
| Approve / request changes | ✔ (own contract) | | |
| Raise dispute | ✔ | ✔ | |
| Resolve dispute | | | ✔ |
| Chat on a contract | ✔ (party) | ✔ (party) | read-only on disputes |
| View wallet / request withdrawal | | ✔ | |
| View platform ledger and reports | | | ✔ |

---

## 3. Requirements

Priority uses **MoSCoW**: **M**ust, **S**hould, **C**ould, **W**on't (this release).

### 3.1 Functional Requirements

**Authentication & Profiles (FR-A)**

| ID | Requirement | Priority |
|---|---|---|
| FR-A1 | Register with email, password and role (Client or Freelancer) | M |
| FR-A2 | Login returns a short-lived access token and a refresh token | M |
| FR-A3 | Freelancer profile: headline, skills, hourly rate, bio | S |
| FR-A4 | Refresh-token rotation and logout | S |
| FR-A5 | Email verification | C |

**Jobs & Proposals (FR-J)**

| ID | Requirement | Priority |
|---|---|---|
| FR-J1 | Client creates a job (title, description, budget, skills, deadline) | M |
| FR-J2 | List/search/filter open jobs with pagination | M |
| FR-J3 | Freelancer submits one proposal per job (cover letter, price, duration) | M |
| FR-J4 | Client views proposals and accepts one; the others are auto-rejected | M |
| FR-J5 | Freelancer can withdraw a proposal before acceptance | S |
| FR-J6 | Client can close or cancel an unhired job | S |

**Contracts & Milestones (FR-C)**

| ID | Requirement | Priority |
|---|---|---|
| FR-C1 | On hire, a contract is created with 1 to 10 milestones (title, description, acceptance criteria, amount, due date) whose amounts sum to the contract total | M |
| FR-C2 | Contract stays `PENDING_FUNDING` until escrow is funded | M |
| FR-C3 | Freelancer submits work per milestone (message plus links or files) | M |
| FR-C4 | Client approves, requests changes (with feedback), or disputes | M |
| FR-C5 | Revision history kept; maximum 3 revision rounds per milestone | S |
| FR-C6 | Activity timeline per contract | S |
| FR-C7 | Auto-approve a submission if the client is silent for 7 days | S |
| FR-C8 | Contract cancellation with refund of unreleased escrow | S |
| FR-C9 | File upload for deliverables (otherwise links only) | C |

**Payments (FR-P)**

| ID | Requirement | Priority |
|---|---|---|
| FR-P1 | Client pays the full contract amount via Razorpay Checkout | M |
| FR-P2 | Contract becomes funded only after a verified webhook | M |
| FR-P3 | Approved milestone triggers release: freelancer wallet credited, platform fee deducted | M |
| FR-P4 | Escrow ledger records every money movement, append-only | M |
| FR-P5 | Refund of unreleased amount via Razorpay Refund API | M |
| FR-P6 | Freelancer wallet view and simulated withdrawal | S |
| FR-P7 | Admin ledger and reconciliation view | S |

**Chat & Notifications (FR-N)**

| ID | Requirement | Priority |
|---|---|---|
| FR-N1 | Real-time chat per contract between client and freelancer | M |
| FR-N2 | Chat history persisted and paginated | M |
| FR-N3 | Live in-app notifications for key events (proposal, hire, funded, submitted, approved, released, dispute) | M |
| FR-N4 | Unread counts and mark as read | S |
| FR-N5 | Typing indicator and online status | C |

**Disputes & Admin (FR-D)**

| ID | Requirement | Priority |
|---|---|---|
| FR-D1 | Either party raises a dispute on a milestone with a reason | S |
| FR-D2 | Admin reviews the timeline, submissions and chat, then resolves: release to freelancer, refund client, or split | S |
| FR-D3 | Admin dashboard: users, contracts, disputes, ledger totals | C |

### 3.2 Non-Functional Requirements

| ID | Category | Requirement (target, validated with k6) |
|---|---|---|
| NFR-1 | Correctness | No double release or double deposit under concurrent or duplicate requests (verified by automated tests) |
| NFR-2 | Performance | p95 latency under 500 ms for read endpoints at 100 concurrent users on the demo VM |
| NFR-3 | Availability | Services restart automatically; a payment-service outage must not lose events (queued in RabbitMQ) |
| NFR-4 | Security | OWASP Top 10 mitigations; passwords hashed (BCrypt); secrets never in the repo; HTTPS in deployment |
| NFR-5 | Auditability | Every state change and money movement is traceable with a timestamp and actor |
| NFR-6 | Maintainability | Layered code, 70% or more unit-test coverage on service and domain logic, linting and formatting enforced in CI |
| NFR-7 | Usability | Responsive UI (desktop and mobile widths), clear status indicators |
| NFR-8 | Portability | Entire system starts with a single `docker compose up` |
| NFR-9 | Documentation | OpenAPI docs for every service; README with setup in under 15 minutes |

---

## 4. Key Use Cases

### UC-1: Happy path (hire, fund, deliver, pay)
1. Client posts job. 2. Freelancer sends proposal. 3. Client accepts; contract and milestones are created (`PENDING_FUNDING`).
4. Client pays through Razorpay; webhook verified; contract `ACTIVE`; ledger `DEPOSIT` recorded.
5. Freelancer starts milestone 1, submits work. 6. Client approves.
7. Payment-service releases funds: freelancer wallet credited, platform fee recorded.
8. Repeat until all milestones are released; contract `COMPLETED`.

### UC-2: Changes requested
Client rejects a submission with feedback, so the milestone returns to `IN_PROGRESS`. Freelancer resubmits (submission #2). Maximum 3 rounds, after which only approve or dispute is allowed.

### UC-3: Dispute
Either party disputes a milestone. The milestone freezes (`DISPUTED`); no release or refund can occur on it. Admin reviews the evidence (submissions, activity log, chat) and chooses RELEASE, REFUND or SPLIT. Payment-service executes the decision.

### UC-4: Cancellation and refund
Before work starts, or by mutual agreement, a contract is cancelled. All unreleased escrow is refunded through Razorpay. Already released milestones are not reversed.

### UC-5: Client silence (auto-approval)
A scheduled job finds submissions pending review for 7 days or more and approves them automatically, then the normal release flow runs.

### UC-6: Payment edge cases
- Browser closes after payment: the webhook still funds the contract.
- Same webhook delivered twice: ignored (idempotent).
- Payment fails or is abandoned: the contract stays `PENDING_FUNDING` and the client can retry with a new order.


---

## 5. System Architecture

### 5.1 Architectural Style
- **Microservices** with a single public entry point (API gateway), **database-per-service** (logical schemas), and **event-driven** integration for cross-service consistency.
- **Synchronous REST** is used where the caller needs an immediate answer (e.g. the client creates a payment order). **Asynchronous events** over RabbitMQ are used for state propagation (e.g. milestone approved leads to funds released).
- Each service uses a **layered architecture**: controller, service, repository, domain.

### 5.2 Service Decomposition (4 services and a gateway)

| Service | Port | Responsibility | Owns data |
|---|---|---|---|
| **api-gateway** | 8080 | Single entry point, routing, JWT validation, CORS, rate limiting | none |
| **user-service** | 8081 | Registration, login, tokens, profiles, roles | users, profiles |
| **core-service** | 8082 | Jobs, proposals, hiring, contracts, milestones, submissions, disputes, activity log, scheduled auto-approval | job and contract data |
| **payment-service** | 8083 | Razorpay orders and webhooks, escrow ledger, wallet, refunds, withdrawals | payments, ledger |
| **chat-service** | 8084 | WebSocket (STOMP) chat, notification storage and push | messages, notifications |

> **Design note:** Jobs and contracts are deliberately in one deployable (`core-service`), organised as two internal modules (`job` and `contract` packages). They change together and are tightly coupled; splitting them would add network calls and consistency problems without benefit in a 1-month project. See ADR-003.

### 5.3 System Context Diagram

```mermaid
flowchart LR
    C[Client user] -->|HTTPS| FE
    F[Freelancer user] -->|HTTPS| FE
    A[Admin user] -->|HTTPS| FE
    FE[React SPA] -->|REST + WebSocket| GW[API Gateway]
    GW --> US[user-service]
    GW --> CS[core-service]
    GW --> PS[payment-service]
    GW --> CH[chat-service]
    PS <-->|Orders, Refunds, Webhooks| RZP[(Razorpay)]
    CS <-->|Events| MQ{{RabbitMQ}}
    PS <-->|Events| MQ
    CH <-->|Events| MQ
    US --> DB1[(users schema)]
    CS --> DB2[(core schema)]
    PS --> DB3[(payment schema)]
    CH --> DB4[(chat schema)]
```

### 5.4 Communication Patterns

**Synchronous (REST through the gateway, or service to service internally)**

| Caller | Callee | Purpose |
|---|---|---|
| Frontend | gateway, then any service | All user-facing APIs |
| payment-service | core-service | Fetch contract amount and parties when creating an order (validates the amount server-side; the client never sends the price) |
| chat-service | core-service | Verify a user is a party to the contract before allowing chat access |

Internal calls use Spring `RestClient` (or OpenFeign) with timeouts and Resilience4j circuit breakers.

**Asynchronous (RabbitMQ, topic exchange `escrowhire.events`)**

| Event (routing key) | Producer | Consumers | Meaning |
|---|---|---|---|
| `proposal.received` | core | chat | Notify client of a new proposal |
| `contract.created` | core | chat, payment | Create the chat conversation; payment may pre-register the contract |
| `contract.funded` | payment | core, chat | Escrow funded; activate contract, notify both |
| `milestone.submitted` | core | chat | Notify client |
| `milestone.changes_requested` | core | chat | Notify freelancer |
| `milestone.approved` | core | payment | Release funds for this milestone |
| `funds.released` | payment | core, chat | Mark milestone `RELEASED`; notify freelancer |
| `contract.cancelled` | core | payment | Refund unreleased escrow |
| `refund.processed` | payment | core, chat | Confirm refund; notify client |
| `dispute.raised` | core | chat | Notify the other party and admin |
| `dispute.resolved` | core | payment | Execute the admin decision (release, refund or split) |

**Reliability patterns**
- **Transactional Outbox:** a service writes the state change and an `outbox_events` row in the same DB transaction; a small publisher job sends it to RabbitMQ. This avoids "DB updated but event lost".
- **Idempotent consumers:** every consumer records processed event IDs (or relies on unique constraints) so redelivery is harmless.
- **Dead-letter queue** per consumer queue for poison messages, with limited retries and exponential backoff.

### 5.5 Real-Time Design (chat-service)
- **Protocol:** WebSocket with STOMP over SockJS fallback (`/ws` endpoint).
- **Authentication:** the JWT is sent in the STOMP `CONNECT` header and validated by a `ChannelInterceptor`.
- **Authorisation:** on `SUBSCRIBE` to `/topic/contract.{id}`, the interceptor confirms the user is a party to that contract (cached lookup to core-service).
- **Destinations:**
  - Send: `/app/chat.send` (payload: contractId, text)
  - Receive chat: `/topic/contract.{contractId}`
  - Receive personal notifications: `/user/queue/notifications`
- **Persistence:** every message is saved before being broadcast; history is fetched via REST with pagination.
- **Event-driven notifications:** chat-service consumes RabbitMQ events, stores a `notification` row, and pushes it to the target user's queue.
- **Scaling note:** one instance is used for the demo. For several instances, use a broker relay (RabbitMQ STOMP plugin) so messages reach users connected to other instances.

### 5.6 Container Diagram (runtime)

```mermaid
flowchart TB
    subgraph Browser
      SPA[React SPA]
    end
    subgraph Docker Host
      NG[Nginx: TLS + static files + reverse proxy]
      GW[api-gateway :8080]
      US[user-service :8081]
      CS[core-service :8082]
      PS[payment-service :8083]
      CH[chat-service :8084]
      PG[(PostgreSQL 16)]
      MQ{{RabbitMQ}}
      OBS[Prometheus + Grafana optional]
    end
    SPA --> NG --> GW
    NG -->|/ws upgrade| CH
    GW --> US & CS & PS & CH
    US & CS & PS & CH --> PG
    CS & PS & CH --> MQ
    PS -->|webhook inbound via gateway| GW
```

---

## 6. Domain Model & State Machines

### 6.1 Core Entities (summary)
`User` → has `Role` (CLIENT, FREELANCER, ADMIN). `Job` (owned by client) → many `Proposal`s (from freelancers). Accepting a proposal creates one `Contract` with many `Milestone`s. Each milestone has many `MilestoneSubmission`s. A milestone may have one `Dispute`. Money is recorded in `LedgerEntry` rows tied to a contract.

### 6.2 State Machines
Invalid transitions must be rejected in the domain layer (an enum with an `allowedTransitions` map, or a guard method on the aggregate), never only in the UI.

**Job**
```mermaid
stateDiagram-v2
    [*] --> OPEN
    OPEN --> HIRED: proposal accepted
    OPEN --> CANCELLED: client cancels
    HIRED --> CLOSED: contract completed
    HIRED --> OPEN: contract cancelled before funding
```

**Proposal:** `SUBMITTED → ACCEPTED | REJECTED | WITHDRAWN`

**Contract**
```mermaid
stateDiagram-v2
    [*] --> PENDING_FUNDING
    PENDING_FUNDING --> ACTIVE: contract.funded
    PENDING_FUNDING --> CANCELLED: client cancels
    ACTIVE --> COMPLETED: all milestones released
    ACTIVE --> CANCELLED: cancel with refund of unreleased escrow
    ACTIVE --> IN_DISPUTE: any milestone disputed
    IN_DISPUTE --> ACTIVE: dispute resolved
```

**Milestone**
```mermaid
stateDiagram-v2
    [*] --> PENDING
    PENDING --> IN_PROGRESS: contract funded and freelancer starts
    IN_PROGRESS --> SUBMITTED: freelancer submits
    SUBMITTED --> IN_PROGRESS: client requests changes
    SUBMITTED --> APPROVED: client approves or auto-approve
    APPROVED --> RELEASED: funds.released
    IN_PROGRESS --> DISPUTED: dispute
    SUBMITTED --> DISPUTED: dispute
    DISPUTED --> RELEASED: admin releases
    DISPUTED --> REFUNDED: admin refunds
    PENDING --> CANCELLED: contract cancelled
    IN_PROGRESS --> CANCELLED: contract cancelled
```

**Payment (Razorpay order)**
`CREATED → PAID | FAILED`; after payment: `PAID → PARTIALLY_REFUNDED | REFUNDED`.

---

## 7. Database Design

**Rules for all services**
- PostgreSQL 16; **Flyway** migrations (`V1__init.sql`, ...) are the only way the schema changes. `spring.jpa.hibernate.ddl-auto=validate`.
- Primary keys: `UUID` (generated in the application) or `BIGINT` identity. Pick one convention and keep it everywhere. UUIDs are recommended because services reference each other's IDs without exposing sequences.
- No cross-service foreign keys. Cross-service references are plain ID columns (validated through APIs or events).
- Money: `BIGINT` in paise, with `currency CHAR(3) DEFAULT 'INR'`.
- Timestamps: `TIMESTAMPTZ`, with `created_at` and `updated_at` on all tables.
- Optimistic locking: `version BIGINT` column on aggregates that change concurrently (contract, milestone, job).
- Index every foreign key and every status column used in queries.

### 7.1 user-service (schema `users_db`)

| Table | Key columns |
|---|---|
| `users` | id, email (unique), password_hash, role, enabled, created_at |
| `profiles` | user_id (PK/FK), display_name, headline, bio, skills (JSONB or text[]), hourly_rate_paise, avatar_url |
| `refresh_tokens` | id, user_id, token_hash, expires_at, revoked (Should) |

### 7.2 core-service (schema `core_db`)

| Table | Key columns |
|---|---|
| `jobs` | id, client_id, title, description, budget_paise, skills, deadline, status, version |
| `proposals` | id, job_id, freelancer_id, cover_letter, price_paise, duration_days, status; unique (job_id, freelancer_id) |
| `contracts` | id, job_id, client_id, freelancer_id, total_paise, platform_fee_bps, status, funded_at, version |
| `milestones` | id, contract_id, seq_no, title, description, acceptance_criteria, amount_paise, due_date, status, revision_count, version |
| `milestone_submissions` | id, milestone_id, submission_no, message, attachments (JSONB), status, reviewer_feedback, submitted_at, reviewed_at |
| `disputes` | id, milestone_id, raised_by, reason, status, resolution (RELEASE/REFUND/SPLIT), split_to_freelancer_paise, resolved_by, resolved_at |
| `activity_log` | id, contract_id, actor_id, type, metadata (JSONB), created_at |
| `outbox_events` | id, aggregate_id, event_type, payload (JSONB), published, created_at |

### 7.3 payment-service (schema `payment_db`)

| Table | Key columns |
|---|---|
| `payments` | id, contract_id, razorpay_order_id (unique), razorpay_payment_id (unique, nullable until paid), amount_paise, status, created_at |
| `ledger_entries` | id, txn_id, contract_id, account_type, account_id, amount_paise (signed), entry_type, milestone_id, reference, created_at |
| `refunds` | id, payment_id, razorpay_refund_id, amount_paise, status, reason |
| `withdrawals` | id, user_id, amount_paise, status (REQUESTED / PROCESSED), created_at |
| `webhook_events` | event_id (unique), type, received_at, processed |
| `outbox_events` | as above |

**Ledger design (double-entry-lite)**

Every money movement is one `txn_id` with several rows whose `amount_paise` sums to **zero**. Accounts:
- `EXTERNAL` (the outside world, i.e. Razorpay and banks)
- `CONTRACT_ESCROW` (account_id = contract_id)
- `USER_WALLET` (account_id = freelancer user_id)
- `PLATFORM_REVENUE`

| Operation | Rows (example: ₹10,000 milestone, 10% fee) |
|---|---|
| **DEPOSIT** (₹20,000) | EXTERNAL −20,000, ESCROW(c) +20,000 |
| **RELEASE** | ESCROW(c) −10,000, USER_WALLET(f) +9,000, PLATFORM_REVENUE +1,000 |
| **REFUND** (₹10,000) | ESCROW(c) −10,000, EXTERNAL +10,000 |
| **WITHDRAWAL** (₹9,000) | USER_WALLET(f) −9,000, EXTERNAL +9,000 |

Invariants (checked by tests and by an admin reconciliation query):
1. `SUM(amount_paise)` over all rows = 0.
2. `SUM` for each `CONTRACT_ESCROW` account is ≥ 0.
3. `SUM` for each `USER_WALLET` account is ≥ 0.
4. Unique constraint on `(entry_type, milestone_id, account_type)` for `RELEASE` prevents duplicate releases (a partial unique index).

Rows are never updated or deleted. Corrections are made by adding reversing transactions.

### 7.4 chat-service (schema `chat_db`)

| Table | Key columns |
|---|---|
| `conversations` | id, contract_id (unique), client_id, freelancer_id |
| `messages` | id, conversation_id, sender_id, body, sent_at; index (conversation_id, sent_at) |
| `notifications` | id, user_id, type, title, body, link, read, created_at |

### 7.5 ERD (core-service, the largest schema)

```mermaid
erDiagram
    JOBS ||--o{ PROPOSALS : receives
    JOBS ||--o| CONTRACTS : "results in"
    CONTRACTS ||--|{ MILESTONES : contains
    MILESTONES ||--o{ MILESTONE_SUBMISSIONS : has
    MILESTONES ||--o| DISPUTES : may_have
    CONTRACTS ||--o{ ACTIVITY_LOG : records
    JOBS {
        uuid id PK
        uuid client_id
        string title
        bigint budget_paise
        string status
        bigint version
    }
    PROPOSALS {
        uuid id PK
        uuid job_id FK
        uuid freelancer_id
        bigint price_paise
        string status
    }
    CONTRACTS {
        uuid id PK
        uuid job_id FK
        uuid client_id
        uuid freelancer_id
        bigint total_paise
        int platform_fee_bps
        string status
        bigint version
    }
    MILESTONES {
        uuid id PK
        uuid contract_id FK
        int seq_no
        bigint amount_paise
        string status
        int revision_count
        bigint version
    }
    MILESTONE_SUBMISSIONS {
        uuid id PK
        uuid milestone_id FK
        int submission_no
        string status
        string reviewer_feedback
    }
    DISPUTES {
        uuid id PK
        uuid milestone_id FK
        string resolution
    }
```

### 7.6 Table Count and MVP Cut
About 20 tables in total across four schemas. For the MVP (Must items only), build: `users`, `profiles`, `jobs`, `proposals`, `contracts`, `milestones`, `milestone_submissions`, `payments`, `ledger_entries`, `webhook_events`, `conversations`, `messages`, `notifications`. Add `disputes`, `activity_log`, `refunds`, `withdrawals`, `refresh_tokens` and `outbox_events` as time allows.

---

## 8. API Design

**Conventions**
- Base path `/api/v1/...`, JSON, standard HTTP status codes.
- Errors use RFC 7807 `application/problem+json` through a global `@ControllerAdvice`.
- Pagination: `?page=0&size=20&sort=createdAt,desc`, returning `{content, page, size, totalElements}`.
- Authentication: `Authorization: Bearer <JWT>`. The gateway validates the token and forwards `X-User-Id` and `X-User-Role` to services.
- Every mutating endpoint that can be retried (payments, approvals) accepts or enforces **idempotency** (unique constraints or an `Idempotency-Key` header).
- Each service publishes OpenAPI docs (springdoc) at `/swagger-ui.html`.

### 8.1 user-service
| Method | Path | Description |
|---|---|---|
| POST | `/auth/register` | Register (role: CLIENT or FREELANCER) |
| POST | `/auth/login` | Returns access and refresh tokens |
| POST | `/auth/refresh` | Rotate tokens |
| GET | `/users/me` | Current user and profile |
| PUT | `/users/me/profile` | Update profile |
| GET | `/users/{id}/public` | Public profile |

### 8.2 core-service
| Method | Path | Description |
|---|---|---|
| POST | `/jobs` | Create job (CLIENT) |
| GET | `/jobs` | Search and list open jobs |
| GET | `/jobs/{id}` | Job detail |
| PATCH | `/jobs/{id}/cancel` | Cancel job |
| POST | `/jobs/{id}/proposals` | Submit proposal (FREELANCER) |
| GET | `/jobs/{id}/proposals` | List proposals (job owner) |
| POST | `/proposals/{id}/accept` | Accept and create contract with milestones (body: milestone list) |
| GET | `/contracts` | My contracts |
| GET | `/contracts/{id}` | Contract with milestones and progress |
| POST | `/contracts/{id}/cancel` | Cancel contract |
| POST | `/milestones/{id}/start` | Freelancer starts milestone |
| POST | `/milestones/{id}/submissions` | Submit work |
| POST | `/milestones/{id}/approve` | Client approves |
| POST | `/milestones/{id}/request-changes` | Client requests changes (feedback) |
| POST | `/milestones/{id}/dispute` | Raise dispute |
| GET | `/contracts/{id}/activity` | Timeline |
| GET | `/admin/disputes` | List disputes (ADMIN) |
| POST | `/admin/disputes/{id}/resolve` | Resolve (RELEASE, REFUND or SPLIT) |

### 8.3 payment-service
| Method | Path | Description |
|---|---|---|
| POST | `/payments/contracts/{contractId}/order` | Create Razorpay order (amount comes from the server, never from the client) |
| POST | `/payments/verify` | Optional client-side signature check for fast UI feedback (webhook remains the source of truth) |
| POST | `/webhooks/razorpay` | Razorpay webhook (public, signature-verified, rate-limited) |
| GET | `/wallet` | Freelancer wallet balance and transactions |
| POST | `/wallet/withdrawals` | Request simulated withdrawal |
| GET | `/admin/ledger` | Ledger entries and reconciliation (ADMIN) |

### 8.4 chat-service
| Method | Path | Description |
|---|---|---|
| GET | `/conversations/by-contract/{contractId}/messages` | Paginated history |
| GET | `/notifications` | My notifications |
| POST | `/notifications/{id}/read` | Mark as read |
| WS | `/ws` | STOMP endpoint (see §5.5) |

---

## 9. Payment & Escrow Design

### 9.1 Money Holding Model
Razorpay collects payments into **the platform's account**. The platform holds the pooled money. The **ledger** records whose money it is (per contract escrow, per freelancer wallet, platform revenue). "Escrow" in this project is therefore a **bookkeeping guarantee** enforced by the ledger invariants, not a separate bank account.

### 9.2 Funding Flow

```mermaid
sequenceDiagram
    participant C as Client (React)
    participant GW as Gateway
    participant PS as payment-service
    participant CS as core-service
    participant R as Razorpay
    C->>GW: POST /payments/contracts/{id}/order
    GW->>PS: forward (user context)
    PS->>CS: GET contract (amount, parties, status)
    CS-->>PS: total_paise, PENDING_FUNDING
    PS->>R: create order (amount, receipt = contractId)
    R-->>PS: order_id
    PS-->>C: order_id + key_id
    C->>R: Razorpay Checkout (card/UPI)
    R-->>C: payment success (client callback)
    R->>PS: POST /webhooks/razorpay (payment.captured / order.paid)
    PS->>PS: verify HMAC signature; dedupe by event id
    PS->>PS: tx: mark payment PAID, insert DEPOSIT ledger rows, write outbox
    PS-->>CS: event contract.funded
    CS->>CS: contract ACTIVE, milestones startable
```

Rules:
- The order amount is read server-side from the contract. The client cannot choose the price.
- The browser's success callback is only a UI hint. **Only the verified webhook funds the contract.**
- Webhook verification: compute HMAC-SHA256 of the **raw request body** with the webhook secret and compare it, in constant time, to the `X-Razorpay-Signature` header. Use the Razorpay Java SDK utility, and read the raw body (do not re-serialise JSON).
- Idempotency: unique `razorpay_payment_id` and unique webhook `event_id`. A repeated event returns `200` with no side effects.

### 9.3 Release Flow

```mermaid
sequenceDiagram
    participant C as Client
    participant CS as core-service
    participant MQ as RabbitMQ
    participant PS as payment-service
    participant CH as chat-service
    C->>CS: POST /milestones/{id}/approve
    CS->>CS: tx: SUBMITTED to APPROVED (version check) + outbox
    CS->>MQ: milestone.approved
    MQ->>PS: deliver
    PS->>PS: tx: lock escrow; check balance and no prior release; insert RELEASE rows (escrow, wallet, fee)
    PS->>MQ: funds.released
    MQ->>CS: milestone RELEASED; contract COMPLETED if last
    MQ->>CH: notify freelancer
```

Platform fee: `fee = round(amount × platform_fee_bps / 10000)`, with the **freelancer receiving amount − fee**, so the rows always sum to the exact amount. The default is 1000 bps (10%), stored per contract so later fee changes do not affect existing contracts.

### 9.4 Refund Flow
1. Trigger: contract cancelled, or an admin resolves a dispute in the client's favour.
2. payment-service computes `refundable = escrow balance` (or the dispute amount) and rejects anything larger than that.
3. Calls Razorpay Refund API with the original `payment_id` and the amount (partial refunds are supported).
4. In one transaction: insert `refunds` row (`PENDING`) and `REFUND` ledger rows (reserving the amount so it cannot also be released).
5. On the `refund.processed` webhook, mark the refund `PROCESSED` and publish `refund.processed`. If Razorpay reports failure, add a reversing ledger transaction.

### 9.5 Dispute Resolution Outcomes
| Decision | Money movement |
|---|---|
| RELEASE | Same as a normal release for the milestone |
| REFUND | Refund the milestone amount to the client |
| SPLIT | Release X to the freelancer (with fee on X) and refund the remainder to the client; X ≤ milestone amount |

### 9.6 Payouts (simulated)
Real payouts to bank accounts need Razorpay Route or RazorpayX with business onboarding and KYC. This project **simulates** payouts: the freelancer's earnings sit in an in-app wallet; a withdrawal creates a `withdrawals` record and a ledger transaction `USER_WALLET → EXTERNAL`, marked `PROCESSED`. State this clearly in the README and demo.

---

## 10. Concurrency & Consistency Strategy

| Scenario | Risk | Mitigation |
|---|---|---|
| Double-click on **Approve** | Two releases | State check inside a transaction + `@Version` on milestone; partial unique index on ledger `RELEASE` per milestone |
| Release and refund race on the same escrow | Negative escrow | `SELECT ... FOR UPDATE` (`@Lock(PESSIMISTIC_WRITE)`) on a per-contract row (e.g. the `payments` or an `escrow_balance` row) before computing the balance |
| Duplicate Razorpay webhook | Double deposit | Unique `event_id` and `razorpay_payment_id`; handler returns 200 for duplicates |
| Two proposals accepted at once | Two contracts per job | `@Version` on job; unique constraint `contracts(job_id)` |
| Auto-approval job on two instances | Double processing | State guard (only `SUBMITTED` moves to `APPROVED`); optionally ShedLock |
| Event delivered twice | Double effect | Idempotent consumers (unique business keys) |
| Service crash between DB write and publish | Lost event | Transactional outbox |
| Payment service down during approval | Release never happens | Queue retains `milestone.approved`; consumer processes on restart; DLQ after max retries |

**Rule of thumb:** *state guards in the domain, uniqueness in the database, locks only where invariants span rows.*

**Proof required:** automated test that fires 20 parallel `approve` calls and asserts exactly one `RELEASE` transaction exists; a test that replays the same webhook 10 times and asserts one `DEPOSIT`.

---

## 11. Security Design

| Area | Design |
|---|---|
| **Passwords** | BCrypt (strength 10 or more); never logged |
| **Tokens** | JWT access token (about 15 minutes, signed HS256 with a strong secret, or RS256 if time permits) + refresh token (opaque, hashed in DB, rotated) |
| **Gateway** | Validates JWT, rejects invalid tokens, injects `X-User-Id` and `X-User-Role`; strips any client-supplied copies of these headers |
| **Service trust** | Downstream services are reachable only on the internal Docker network and trust gateway headers. (Defence in depth: services can also validate the JWT.) |
| **Authorisation** | Role checks (`@PreAuthorize`) **plus ownership checks** in the service layer (e.g. only the contract's client can approve) to prevent IDOR |
| **Input validation** | Bean Validation (`@Valid`) on all DTOs; never bind entities directly to requests |
| **Payments** | Server-side amount; HMAC verification; secrets in environment variables; Razorpay test keys only |
| **Webhook endpoint** | Public but signature-verified, rate-limited, body-size capped |
| **CORS** | Allow only the frontend origin |
| **Transport** | HTTPS through Nginx and Let's Encrypt in deployment |
| **Secrets** | `.env` (git-ignored); `.env.example` committed; never commit keys |
| **File uploads (if built)** | Size and type limits, random file names, access only for the two contract parties |
| **Rate limiting** | Gateway-level limits on login and webhook endpoints |
| **Dependencies** | Dependabot or `mvn versions` and `npm audit` checks in CI |
| **Logging** | No tokens, passwords or full card data in logs (card data never touches your servers; Razorpay Checkout handles it) |

---

## 12. Technology Stack

> **Versioning rule:** use the latest **stable** release of each tool at project start, pin it in the build files, and never upgrade mid-project. Check current versions at [start.spring.io](https://start.spring.io) (Spring Boot and the matching Spring Cloud release train) and on each tool's site before you begin.

### 12.1 Backend

| Concern | Choice | Notes |
|---|---|---|
| Language | **Java 21 (LTS)** | Records for DTOs, modern `switch`, virtual threads optional |
| Framework | **Spring Boot 3.x** | Web, Validation, Data JPA, Security, Actuator, AMQP |
| ORM | **Spring Data JPA + Hibernate** | `ddl-auto=validate`, Flyway owns the schema |
| Gateway | **Spring Cloud Gateway** | Routing, JWT filter, CORS, rate limiting |
| Security | **Spring Security + JJWT** (or Nimbus JOSE) | Stateless JWT; BCrypt |
| Messaging | **RabbitMQ + Spring AMQP** | Topic exchange, DLQs |
| Real-time | **Spring WebSocket (STOMP) + SockJS** | In chat-service |
| Resilience | **Resilience4j** | Timeouts, retries, circuit breaker on service-to-service calls |
| Payments | **Razorpay Java SDK** (`com.razorpay:razorpay-java`) | Orders, signature utils, refunds |
| Scheduling | **`@Scheduled`** (+ ShedLock optional) | Auto-approval, outbox publisher |
| Mapping / boilerplate | **MapStruct, Lombok** | Keep entities out of API responses |
| API docs | **springdoc-openapi** | Swagger UI per service |
| Build | **Maven** (multi-module) | Parent POM manages versions |
| Service discovery | **None (Docker Compose DNS names)** | Eureka is optional; see ADR-006 |

### 12.2 Frontend

| Concern | Choice |
|---|---|
| Framework | **React** (current stable) with **TypeScript** |
| Build tool | **Vite** |
| Routing | React Router |
| Server state | **TanStack Query** (caching, retries, pagination) |
| Client state | Zustand (or Redux Toolkit): auth and UI state only |
| Forms / validation | React Hook Form + Zod |
| HTTP | Axios with an interceptor for the JWT and refresh |
| Real-time | `@stomp/stompjs` + `sockjs-client` |
| Styling | **Tailwind CSS** + a component library (shadcn/ui or MUI) |
| Payments UI | Razorpay Checkout (`checkout.js`) |
| Testing | Vitest + React Testing Library; Playwright for one E2E happy path (optional) |
| Lint / format | ESLint + Prettier |

### 12.3 Data & Infrastructure

| Concern | Choice |
|---|---|
| Database | **PostgreSQL 16**: one server, one schema (and DB user) per service |
| Migrations | **Flyway** |
| Message broker | **RabbitMQ 3.x** (management UI enabled) |
| Files (optional) | MinIO (S3-compatible) in Docker, or links only |
| Containers | **Docker** + **Docker Compose** |
| Reverse proxy / TLS | **Nginx** + Let's Encrypt (Certbot) |
| CI/CD | **GitHub Actions** |
| Registry | GitHub Container Registry (GHCR) or Docker Hub |
| Hosting | One VM (2 to 4 GB RAM or more) *or* Render/Railway + managed Postgres; check current free-tier limits first |
| Webhook tunnel (dev) | **ngrok** or Cloudflare Tunnel |

### 12.4 Testing & Quality Tooling
JUnit 5, Mockito, AssertJ, **Testcontainers** (Postgres, RabbitMQ), Spring Boot Test slices (`@DataJpaTest`, `@WebMvcTest`), **k6** (load test), Postman/Bruno collection (manual and demo), JaCoCo (coverage), Checkstyle or Spotless (formatting), SonarLint in the IDE.

### 12.5 Developer Tooling
IntelliJ IDEA, VS Code, Git + GitHub (private repo, branch protection on `main`), Postman or Bruno, DBeaver/pgAdmin, draw.io or Mermaid for diagrams.

---

## 13. Repository & Code Structure

**Monorepo** (simplest for two people: one clone, one PR flow, one Compose file).

```
escrowhire/
├── README.md                    # overview, setup in <15 min, demo credentials
├── .env.example                 # all environment variables, no real secrets
├── docker-compose.yml           # full stack
├── docker-compose.dev.yml       # infra only (db, rabbitmq) for IDE-based dev
├── backend/
│   ├── pom.xml                  # parent POM (dependency management, plugins)
│   ├── common/                  # shared: event DTOs, error model, utility (keep tiny!)
│   ├── api-gateway/
│   ├── user-service/
│   ├── core-service/
│   ├── payment-service/
│   └── chat-service/
├── frontend/
│   ├── package.json
│   ├── vite.config.ts
│   └── src/
│       ├── api/                 # axios client + typed endpoint functions
│       ├── features/            # auth, jobs, contracts, payments, chat, admin
│       ├── components/          # shared UI
│       ├── hooks/
│       ├── routes/
│       ├── store/
│       └── types/
├── infra/
│   ├── nginx/nginx.conf
│   ├── rabbitmq/definitions.json   # exchange, queues, bindings
│   └── postgres/init.sql           # creates schemas and users
├── docs/
│   ├── architecture.md          # this blueprint (or split from it)
│   ├── adr/                     # one file per decision
│   ├── api/                     # exported OpenAPI + Postman collection
│   ├── erd/                     # diagrams
│   └── demo-script.md
├── load-tests/                  # k6 scripts
└── .github/workflows/           # ci.yml, deploy.yml
```

> Keep `common/` limited to **event payload classes and error DTOs**. Sharing domain entities across services defeats the point of microservices.

### 13.1 Package Layout (every service)

```
com.escrowhire.<service>
├── config/            # security, rabbit, web, openapi, scheduling config
├── controller/        # REST controllers (thin): map HTTP to service calls
├── service/           # business logic and transaction boundaries
├── domain/            # entities, enums, state-machine guards, value objects
├── repository/        # Spring Data interfaces
├── dto/               # request/response records
├── mapper/            # MapStruct mappers
├── event/             # event publishers, listeners, outbox
├── exception/         # custom exceptions + @ControllerAdvice
└── client/            # REST clients for other services
```

Rules: controllers never touch repositories; entities never leave the service layer; all state transitions go through domain methods (e.g. `milestone.approve()`), which throw if the transition is illegal.

---

## 14. Development Environment & Engineering Standards

### 14.1 Local Setup
- **Prerequisites:** JDK 21, Maven, Node.js (LTS), Docker Desktop, Git.
- `docker compose -f docker-compose.dev.yml up -d` starts PostgreSQL and RabbitMQ; services run from the IDE with `dev` profiles; the frontend runs with `npm run dev`.
- `docker compose up --build` starts everything in containers (the NFR-8 requirement).

### 14.2 Configuration & Secrets
All config is externalised through environment variables, with one `application.yml` per service and `application-dev.yml` and `application-prod.yml` profiles.

| Variable | Used by |
|---|---|
| `JWT_SECRET`, `JWT_ACCESS_TTL`, `JWT_REFRESH_TTL` | gateway, user-service |
| `DB_URL`, `DB_USER`, `DB_PASSWORD` (per service) | all services |
| `RABBITMQ_HOST`, `RABBITMQ_USER`, `RABBITMQ_PASSWORD` | core, payment, chat |
| `RAZORPAY_KEY_ID`, `RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET` | payment-service |
| `PLATFORM_FEE_BPS` | core (stored per contract at creation) |
| `FRONTEND_ORIGIN` | gateway (CORS) |

### 14.3 Git Workflow
- `main` is always deployable and protected (PR plus 1 review plus passing CI).
- **Short-lived feature branches:** `feat/<service>-<topic>`, `fix/...`, `docs/...`.
- **Conventional Commits:** `feat(payment): verify webhook signature`.
- Small PRs (under about 400 lines). Each developer reviews the other's PRs within a day. This is what keeps two people's code consistent.
- Tag a release at the end of each week (`v0.1`, `v0.2`, ...).

### 14.4 Coding Standards
- Java: Google Java Style (via Spotless/Checkstyle); constructor injection; no field injection; DTOs as records; no business logic in controllers; no `@Transactional` on controllers.
- Never return entities from APIs. Never log secrets or PII.
- REST naming: plural nouns, verbs only for actions (`/approve`).
- Frontend: feature-folder structure, typed API layer, no business rules only in the UI.
- Every public endpoint has: validation, authorisation, an OpenAPI annotation, and at least one test.

### 14.5 Definition of Done (per task)
1. Code merged to `main` through a reviewed PR.
2. Unit and/or integration tests written and passing.
3. Endpoint documented in OpenAPI; Postman request added.
4. No new lint or security warnings.
5. Works in `docker compose up` (not just in the IDE).

---

## 15. Testing Strategy

| Level | Scope | Tools | Target |
|---|---|---|---|
| **Unit** | Domain state machines, fee calculation, ledger invariants, validators | JUnit 5, Mockito, AssertJ | 70%+ on `domain` and `service` |
| **Repository / slice** | Queries, constraints, locking behaviour | `@DataJpaTest` + Testcontainers (real Postgres) | All custom queries and unique constraints |
| **Web slice** | Validation, status codes, security rules | `@WebMvcTest`, MockMvc | Each controller |
| **Integration** | Service + DB + RabbitMQ | `@SpringBootTest` + Testcontainers | Key flows per service |
| **Concurrency** | Race conditions | `ExecutorService` + `CountDownLatch` | See §10 proofs |
| **Cross-service E2E** | Full journey through the gateway | Docker Compose + Postman/Newman or Playwright | 1 happy path, 1 refund path |
| **Load** | Read endpoints and approve flow | k6 | Report in README |
| **Security** | Authorisation (IDOR) tests | MockMvc with different users | Every ownership rule |

### Mandatory Test Cases (the ones a reviewer will ask about)
1. Milestone transitions: every illegal jump is rejected.
2. Fee math: `fee + payout == amount` for many amounts (property-style loop), including odd paise values.
3. 20 parallel approvals produce exactly one release.
4. Same webhook replayed 10 times produces exactly one deposit.
5. Forged webhook (bad signature) is rejected with no state change.
6. A refund larger than escrow is rejected; escrow never goes negative.
7. A client cannot approve another client's milestone (403/404).
8. Ledger reconciliation query returns a zero sum after a full scenario.
9. Event redelivery to payment-service does not double-release.

### Test Data
Seed script (`dev` profile only) creating: 1 admin, 2 clients, 3 freelancers, 5 jobs, 1 contract in each state. This also powers the demo.

---

## 16. Deployment & CI/CD

### 16.1 Environments
| Env | Purpose | How |
|---|---|---|
| **Local dev** | Daily work | IDE plus `docker-compose.dev.yml` |
| **Local full** | Integration check | `docker compose up --build` |
| **Demo / staging** | Public URL for evaluation | One VM, or a managed platform |

### 16.2 Containers
- One multi-stage `Dockerfile` per backend service (build with Maven, run on a slim JRE image as a non-root user), with `HEALTHCHECK` through Actuator.
- Frontend: build with Node, serve static files through Nginx.
- Compose defines: `postgres` (volume), `rabbitmq` (volume, management port internal-only), five Java services, `nginx`, with `depends_on` plus health checks, and one internal network. **Only Nginx publishes ports** (80/443).
- Memory: set `JAVA_OPTS=-Xmx256m` (or similar) per service so several JVMs fit on a small VM.

### 16.3 Nginx Essentials
- Serve the React build at `/`; proxy `/api/` to the gateway.
- Proxy `/ws` to chat-service with `proxy_http_version 1.1` and the `Upgrade` and `Connection` headers (otherwise chat silently fails).
- TLS through Certbot; redirect HTTP to HTTPS.
- Allow the Razorpay webhook path through without auth but with rate limiting.

### 16.4 CI Pipeline (GitHub Actions, `ci.yml`, on every PR)
1. Checkout, set up JDK 21 and Node.
2. Backend: `mvn -B verify` (unit and integration tests with Testcontainers, coverage report).
3. Frontend: `npm ci`, lint, test, build.
4. Dependency check (`npm audit`, OWASP dependency-check optional).
5. Fail the PR on any red step.

### 16.5 CD Pipeline (`deploy.yml`, on tag or merge to `main`)
1. Build and push images to the registry.
2. SSH to the VM, `docker compose pull && docker compose up -d`.
3. Smoke test: hit `/actuator/health` and one API call; fail loudly if it breaks.

### 16.6 Deployment Gotchas
- Razorpay webhook needs a **public HTTPS URL**: set it in the Razorpay dashboard (test mode) and keep the webhook secret in env vars.
- Use **test keys only**; there is no live mode without KYC.
- Back up the Postgres volume before demo day (`pg_dump`).
- Keep a recorded demo video as a fallback if the live environment fails.

---

## 17. Observability

| Need | Approach |
|---|---|
| **Health** | Spring Actuator `/actuator/health` (liveness and readiness), used by Docker health checks |
| **Logging** | Structured JSON logs (Logback), one line per request with a **correlation ID** (`X-Request-Id` generated at the gateway, propagated to services and event headers) |
| **Metrics** | Micrometer, Prometheus endpoint; Grafana dashboard optional (requests, error rate, queue depth, payments processed) |
| **Business metrics** | Counters for contracts funded, milestones released, webhooks rejected, DLQ messages |
| **Tracing** | Optional: Micrometer Tracing with Zipkin (if time allows) |
| **Alerts (demo-level)** | Admin dashboard widget: "DLQ not empty", "ledger reconciliation ≠ 0" |

---

## 18. Risk Register

| # | Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|---|
| R1 | Too many services, too much infrastructure time | High | High | Four services only; Compose from day 1; **vertical slice by day 10** |
| R2 | Razorpay webhook testing blocked locally | Medium | High | ngrok/Cloudflare Tunnel early in week 2; keep a Postman script that replays signed sample webhooks |
| R3 | RabbitMQ event debugging eats time | Medium | Medium | Start with REST calls behind an interface; swap in events after the happy path works; keep DLQ and logs visible |
| R4 | Ledger bug (wrong sums) | Medium | High | Invariant tests, reconciliation query, build ledger early, test heavily |
| R5 | Frontend lags behind backend | Medium | Medium | Agree API contracts (OpenAPI) before coding; frontend develops against mock data in week 1 |
| R6 | WebSocket issues in deployment (proxy, CORS) | Medium | Medium | Test through Nginx in week 3, not in week 4; SockJS fallback |
| R7 | Scope creep (extra features) | High | Medium | MoSCoW list is frozen at day 2; new ideas go to "Won't (this release)" |
| R8 | One teammate unavailable | Low | High | Pair on payment and ledger code; both can run the whole stack; PR reviews spread knowledge |
| R9 | Memory limits on the demo VM | Medium | Medium | JVM `-Xmx` limits; merge services if needed; local-demo fallback |
| R10 | Demo failure on presentation day | Medium | High | Seeded data, recorded video, `pg_dump` backup, rehearsed script |
| R11 | Regulatory misunderstanding in viva | Low | Medium | Prepared answer: academic demo, test mode, simulated payouts (see §21) |

---

## 19. 4-Week Delivery Plan

**Team roles (rotating review, fixed ownership)**
- **Dev A: Backend/Payments lead:** gateway, core-service, payment-service, ledger, RabbitMQ, concurrency tests.
- **Dev B: Frontend/Real-time lead:** React app, user-service, chat-service, notifications, Nginx/deploy.
- Both: write the tests for their own code, review each other's PRs, and pair on the ledger and the webhook.

### Week 1: Foundation & design freeze
| Days | Dev A | Dev B |
|---|---|---|
| 1 to 2 | Repo, parent POM, Compose (Postgres, RabbitMQ), Flyway baseline; freeze requirements and API contracts | Vite/React/TS/Tailwind setup, routing, API client skeleton; UI wireframes |
| 3 to 5 | api-gateway (routes, JWT filter), core-service: jobs and proposals | user-service: register/login/JWT, profiles; auth pages and job list/post pages |
| 6 to 7 | Hire flow creates contract and milestones; OpenAPI published | Proposal pages, accept/hire UI, role-based navigation |

**Exit criteria:** a client can register, post a job; a freelancer can propose; the client can hire; this runs on Compose. Tag `v0.1`.

### Week 2: The money flow (vertical slice)
| Days | Dev A | Dev B |
|---|---|---|
| 8 to 10 | payment-service: Razorpay order, webhook verify, `DEPOSIT` ledger; **contract funded** | Checkout UI, contract page, milestone list and status badges |
| 10 to 12 | Milestone state machine, submissions, approve; release with fee; first REST-based flow, then events | Submission form (links), review UI (approve/request changes), wallet page |
| 13 to 14 | Outbox and RabbitMQ events for `milestone.approved` and `funds.released`; idempotency tests | Integrate and fix; progress bar on the contract page |

**Day 10 checkpoint (hard):** full path *post, hire, fund, submit, approve, release* works end to end, even if ugly. If not, **cut scope now** (drop disputes, activity log, auto-approval). Tag `v0.2`.

### Week 3: Real-time, resilience and extras
| Days | Dev A | Dev B |
|---|---|---|
| 15 to 17 | Refund flow and cancellation; request-changes revisions; concurrency tests (§10) | chat-service: STOMP, persistence, history API; chat panel on the contract page |
| 18 to 20 | Disputes plus admin resolve (release/refund/split); auto-approval job | Notifications (live toasts, unread count); admin dispute screen |
| 21 | Ledger reconciliation endpoint; DLQ handling | Test chat and notifications through Nginx |

**Exit criteria:** all Must and most Should requirements done; features frozen at end of day 21. Tag `v0.3`.

### Week 4: Hardening, deployment, documentation
| Days | Dev A | Dev B |
|---|---|---|
| 22 to 23 | Bug fixing, security tests (IDOR), k6 load test, coverage gaps | UI polish, empty and error states, responsive fixes, seed/demo data |
| 24 to 25 | Dockerfiles final, CI/CD, deploy to VM, HTTPS, webhook URL | README, OpenAPI export, Postman collection, architecture diagrams |
| 26 to 27 | Full regression; backups; rehearse the demo together | Record the demo video; prepare slides and viva notes |
| 28 | Buffer / release `v1.0` | Buffer / final checks |

> **Rule:** after day 21, **no new features**. Only fixes, tests, deployment and documentation.

### Milestone Summary
| Date marker | Milestone |
|---|---|
| Day 2 | Requirements and API contracts frozen |
| Day 7 | Hiring flow on Compose (`v0.1`) |
| **Day 10** | **End-to-end money flow works (vertical slice)** |
| Day 14 | Events, idempotency, wallet (`v0.2`) |
| Day 21 | Feature freeze (`v0.3`) |
| Day 25 | Deployed with HTTPS |
| Day 28 | `v1.0`, demo-ready |

---

## 20. Deliverables Checklist

**Code**
- [ ] Monorepo with all services, frontend, infra and CI
- [ ] `docker compose up` works from a clean clone
- [ ] Seed data for demo

**Documentation**
- [ ] README (overview, architecture picture, setup, env vars, demo credentials, known limitations)
- [ ] This blueprint (architecture, ERD, state machines, sequence diagrams)
- [ ] ADRs (`docs/adr/`)
- [ ] OpenAPI export and Postman/Bruno collection
- [ ] Test report (coverage, concurrency proof, k6 results)

**Demo**
- [ ] Live deployment (or a recorded video as a fallback)
- [ ] Demo script (§21), tested accounts, Razorpay test card/UPI details written down
- [ ] Slide deck: problem, architecture, money flow, concurrency, demo, limitations, future work

---

## 21. Demo & Viva Preparation

### 21.1 Seven-Minute Demo Script
1. **Problem (30 s):** trust gap between clients and freelancers.
2. **Setup (30 s):** two browsers side by side: Client and Freelancer (plus a third tab for Admin).
3. Client posts a job; freelancer proposes; client hires (milestones appear).
4. Client funds through Razorpay test checkout; both screens flip to **ACTIVE** live.
5. Freelancer submits milestone 1; the client gets a **live notification**; **chat** between them.
6. Client requests changes once; freelancer resubmits; client approves.
7. Wallet shows the payout and platform fee; show the **ledger** rows summing to zero.
8. **Dispute** on milestone 2; admin resolves with a split; show the refund and release.
9. Show the concurrency test output and the architecture diagram (1 minute).

### 21.2 Questions to Expect, and Short Answers
| Question | Answer |
|---|---|
| Why microservices for this size? | To practise service boundaries, independent deployability and async integration; we kept services few and merged jobs/contracts to avoid needless complexity (ADR-003). |
| How do you prevent double payment or release? | State guards, `@Version`, database unique constraints and idempotent webhook/event handling; proven with parallel tests. |
| What if payment-service is down when a milestone is approved? | The event waits in RabbitMQ (outbox guarantees it was published); it is processed on restart. |
| Why a ledger instead of a balance column? | Append-only entries are auditable and make errors correctable without losing history; balances are derived. |
| Is this real escrow? | It is a software model of escrow. Holding others' money commercially is regulated; this is an academic project on Razorpay test mode with simulated payouts. |
| How would this scale? | Stateless services behind the gateway scale horizontally; chat needs a broker relay; DB gets read replicas and partitioning of the ledger. |
| What did you not build? | Real payouts, KYC, multi-currency, tax invoices; listed in the README as future work. |
| Why not Upwork? | We are not competing; the project demonstrates secure payment handling and real-time collaboration. A niche (campus gigs) is the natural product angle. |

---

## 22. Architecture Decision Records

*(Copy each into `docs/adr/NNN-title.md` using the format: Context, Decision, Consequences.)*

| ADR | Decision | Reason | Trade-off |
|---|---|---|---|
| **001** | Microservices with a gateway | Learning goals; independent payment boundary | More infrastructure than a monolith |
| **002** | Database per service (one Postgres server, separate schemas) | Isolation without running four DB servers | Shared server is a single point of failure (acceptable for the demo) |
| **003** | Merge jobs and contracts into `core-service` | Tight coupling; fewer network hops; saves time | Larger service; split later if needed |
| **004** | Money stored as integer paise | Avoids floating-point errors | Needs formatting in the UI |
| **005** | Append-only double-entry-lite ledger | Auditability, invariants, safe corrections | More rows and a slightly harder model than a balance column |
| **006** | No Eureka or Config Server; use Compose DNS and env vars | Fewer moving parts for a 1-month project | Static service addresses |
| **007** | RabbitMQ with the transactional outbox | Reliable async integration, simpler than Kafka for this scale | Outbox publisher job to maintain |
| **008** | Webhook as the source of truth for funding | Browser callbacks are unreliable and forgeable | Needs a public URL in dev (tunnel) |
| **009** | Simulated payouts | Real payouts need KYC and business onboarding | Demo-only withdrawals |
| **010** | Flyway migrations with `ddl-auto=validate` | Reproducible schema across environments | Every change needs a migration file |
| **011** | JWT validated at the gateway; services trust internal headers | Simple and fast | Services must never be exposed publicly; mitigate with service-level validation if time permits |
| **012** | Links-only deliverables first; file upload is optional | Saves several days | Less convenient for users |
| **013** | Monorepo | Easiest coordination for 2 developers | Larger CI runs; mitigated with path filters if needed |
| **014** | STOMP over WebSocket (with SockJS) | Native Spring support, topic and user destinations | Needs a broker relay to scale to several instances |

---

## 23. Glossary

| Term | Meaning |
|---|---|
| **Escrow** | Money held by a neutral party until agreed conditions are met |
| **Milestone** | A defined piece of work with an amount, deliverable and acceptance criteria |
| **Ledger** | Append-only record of all money movements |
| **Paise** | 1/100 of a rupee; the integer unit used for all amounts |
| **Webhook** | An HTTP callback sent by Razorpay to our server when payment events occur |
| **Idempotency** | Performing an operation many times has the same effect as once |
| **Outbox pattern** | Writing events to a DB table in the same transaction as the state change, then publishing them reliably |
| **DLQ** | Dead-letter queue: where messages go after repeated processing failures |
| **IDOR** | Insecure direct object reference: accessing another user's data by guessing an ID |
| **MoSCoW** | Must / Should / Could / Won't prioritisation |
| **ADR** | Architecture Decision Record |
| **STOMP** | Simple text-oriented messaging protocol used over WebSocket |
| **bps** | Basis points; 100 bps = 1% (1000 bps = 10%) |

---

*End of document. Review this blueprint together on day 1, agree the open choices (UUID vs BIGINT IDs, Zustand vs Redux, component library, hosting target), record them as ADRs, and then freeze the requirements.*
