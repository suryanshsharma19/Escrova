# EscrowHire: 8-Table Database Design

| | |
|---|---|
| **Constraint** | Maximum 7 to 8 tables for the whole project (project guide requirement) |
| **Result** | **8 tables**, every core feature kept |
| **Database** | PostgreSQL 16 |
| **Companion files** | `EscrowHire_ERD_8_Tables.mermaid` (diagram) and `schema.sql` (the DDL below, ready for a Flyway `V1__init.sql`) |

> This is the **real, implementable** schema. Build exactly this, and show exactly this in your report and viva. The earlier 25-table design is kept only as a reference in `erd-reference-25-tables.md`.

---

## 1. The 8 Tables

| # | Table | Owner (service) | Replaces (from the 25-table design) |
|---|---|---|---|
| 1 | `users` | user-service | `users`, `profiles` (profile columns merged in) |
| 2 | `jobs` | marketplace-service | n/a |
| 3 | `proposals` | marketplace-service | n/a |
| 4 | `contracts` | marketplace-service | `contracts`, `payments`, `escrow_accounts` (Razorpay IDs and escrow counters merged in) |
| 5 | `milestones` | marketplace-service | `milestones`, `milestone_submissions`, `disputes` (as JSONB columns) |
| 6 | `ledger_entries` | marketplace-service | `ledger_transactions`, `ledger_entries`, `wallets`, `refunds`, `withdrawals` |
| 7 | `messages` | chat-service | `messages`, `conversations` |
| 8 | `notifications` | chat-service | n/a |

Removed outright: `refresh_tokens`, `activity_log`, `webhook_events`, both outbox tables, both processed-events tables (replacements in §4).

---

## 2. ERD

```mermaid
erDiagram
    %% ===== user-service =====
    USERS {
        uuid id PK
        string email UK
        string password_hash
        string role "CLIENT / FREELANCER / ADMIN"
        string display_name
        string headline
        text bio
        jsonb skills
        bigint hourly_rate_paise
        boolean enabled
        timestamptz created_at
        timestamptz updated_at
    }

    %% ===== marketplace-service (jobs, contracts, milestones, escrow, ledger) =====
    JOBS ||--o{ PROPOSALS : "receives"
    JOBS ||--o{ CONTRACTS : "results in"
    PROPOSALS ||--o| CONTRACTS : "accepted as"
    CONTRACTS ||--|{ MILESTONES : "contains"
    CONTRACTS ||--o{ LEDGER_ENTRIES : "money movements"
    MILESTONES ||--o{ LEDGER_ENTRIES : "release or refund"

    JOBS {
        uuid id PK
        uuid client_id "ref users.id"
        string title
        text description
        bigint budget_paise
        jsonb skills
        date deadline
        string status "OPEN / HIRED / CLOSED / CANCELLED"
        bigint version
        timestamptz created_at
        timestamptz updated_at
    }
    PROPOSALS {
        uuid id PK
        uuid job_id FK
        uuid freelancer_id "ref users.id"
        text cover_letter
        bigint price_paise
        int duration_days
        string status "SUBMITTED / ACCEPTED / REJECTED / WITHDRAWN"
        timestamptz created_at
    }
    CONTRACTS {
        uuid id PK
        uuid job_id FK
        uuid proposal_id FK
        uuid client_id "ref users.id"
        uuid freelancer_id "ref users.id"
        bigint total_paise
        int platform_fee_bps
        string status "PENDING_FUNDING / ACTIVE / IN_DISPUTE / COMPLETED / CANCELLED"
        string razorpay_order_id UK
        string razorpay_payment_id UK
        bigint funded_paise "escrow in"
        bigint released_paise "escrow out to freelancer and fee"
        bigint refunded_paise "escrow out to client"
        timestamptz funded_at
        timestamptz completed_at
        timestamptz cancelled_at
        bigint version
        timestamptz created_at
        timestamptz updated_at
    }
    MILESTONES {
        uuid id PK
        uuid contract_id FK
        int seq_no
        string title
        text description
        jsonb acceptance_criteria
        bigint amount_paise
        date due_date
        string status "PENDING / IN_PROGRESS / SUBMITTED / APPROVED / RELEASED / DISPUTED / REFUNDED / CANCELLED"
        int revision_count
        jsonb submissions "history: message, links, feedback, status, times"
        jsonb dispute "null or reason, resolution, split amount, admin, times"
        timestamptz submitted_at
        timestamptz approved_at
        timestamptz released_at
        bigint version
        timestamptz created_at
        timestamptz updated_at
    }
    LEDGER_ENTRIES {
        uuid id PK
        uuid txn_id "groups the legs of one operation"
        string type "DEPOSIT / RELEASE / REFUND / WITHDRAWAL"
        uuid contract_id FK
        uuid milestone_id FK
        string account_type "EXTERNAL / CONTRACT_ESCROW / USER_WALLET / PLATFORM_REVENUE"
        uuid account_id "contract id or user id, null for EXTERNAL and PLATFORM"
        bigint amount_paise "signed, each txn sums to zero"
        string reference "razorpay payment or refund id"
        timestamptz created_at
    }

    %% ===== chat-service =====
    MESSAGES {
        uuid id PK
        uuid contract_id "ref contracts.id"
        uuid sender_id "ref users.id"
        text body
        timestamptz sent_at
    }
    NOTIFICATIONS {
        uuid id PK
        uuid user_id "ref users.id"
        string type
        string title
        string body
        string link
        boolean is_read
        string source_event_id
        timestamptz created_at
    }

    %% ===== cross-service LOGICAL references (no DB foreign keys) =====
    USERS ||..o{ JOBS : "posts"
    USERS ||..o{ PROPOSALS : "submits"
    USERS ||..o{ CONTRACTS : "party to"
    USERS ||..o{ MESSAGES : "sends"
    USERS ||..o{ NOTIFICATIONS : "receives"
    CONTRACTS ||..o{ MESSAGES : "chat per contract"
```

Solid lines are real foreign keys inside one service. Dotted lines are logical references across services (no database foreign key).

---

## 3. Services (reduced from 4 to 3 plus the gateway)

With only 8 tables, the services are regrouped so that **each service still owns its own tables**:

| Service | Tables | Notes |
|---|---|---|
| **api-gateway** | none | Routing, JWT validation |
| **user-service** | `users` | Register, login, profile |
| **marketplace-service** | `jobs`, `proposals`, `contracts`, `milestones`, `ledger_entries` | Jobs, hiring, milestones, disputes, **and the payment module** (Razorpay, escrow, ledger, wallet) |
| **chat-service** | `messages`, `notifications` | WebSocket chat and live notifications |

The payment logic becomes a clearly separated **package (`payment`) inside marketplace-service**. That keeps escrow changes and ledger inserts in one local database transaction. It can be extracted into its own service later because its only table is `ledger_entries`.

---

## 4. How Each Removed Table Is Replaced

| Removed | Replacement | Trade-off to know |
|---|---|---|
| `profiles` | Columns on `users` | None for this scale |
| `payments` | `razorpay_order_id`, `razorpay_payment_id` (both UNIQUE) and `funded_at` on `contracts` | One payment per contract (full upfront funding is the design anyway) |
| `escrow_accounts` | `funded_paise`, `released_paise`, `refunded_paise` on `contracts`, with `CHECK (funded - released - refunded >= 0)` | Escrow can never go negative, even on a code bug |
| `wallets` | **Derived:** `SUM(amount_paise)` of `USER_WALLET` ledger rows | Slightly slower read; fine at this scale; a per-user advisory lock protects withdrawals |
| `ledger_transactions` | `txn_id` and `type` columns directly on `ledger_entries` | Partial unique indexes on the escrow leg give the same at-most-once guarantees |
| `refunds`, `withdrawals` | Ledger rows of type `REFUND` / `WITHDRAWAL`; the Razorpay refund ID goes in `reference` | Refund counted when the Razorpay refund call succeeds; no separate PENDING state |
| `milestone_submissions` | `milestones.submissions` JSONB array (full revision history kept) | Cannot query submissions across milestones in plain SQL; not needed |
| `disputes` | `milestones.dispute` JSONB plus milestone status `DISPUTED` | Admin queue is `WHERE status = 'DISPUTED'`; one dispute per milestone enforced by the state machine |
| `conversations` | Chat is keyed by `messages.contract_id`; the two parties come from the contract | chat-service checks membership with a cached call to marketplace-service |
| `refresh_tokens` | Stateless refresh JWT (longer expiry, different signing claim) | A stolen refresh token cannot be revoked individually; mitigate with short lifetimes and rotating the signing key when needed |
| `activity_log` | Timeline built from milestone timestamps, the `submissions` JSONB and the ledger | Less detailed than a dedicated log; fine for the demo timeline |
| `webhook_events` | Idempotency by state guard (`status = PENDING_FUNDING`), `UNIQUE razorpay_payment_id`, and `uq_deposit_once` | Replayed webhooks are harmless without a table |
| Outbox / processed-events | Publish to RabbitMQ **after commit**; consumers dedupe on `notifications (user_id, source_event_id)` | A crash between commit and publish can lose a *notification* (never money, since payments are in-process now) |

---

## 5. How the Key Flows Work on 8 Tables

**Funding (webhook)**
1. Verify the HMAC signature on the raw body.
2. `SELECT ... FOR UPDATE` the contract row (or rely on `@Version`).
3. If `status = PENDING_FUNDING` and `razorpay_payment_id IS NULL`: set the payment ID, `funded_paise = total_paise`, `status = ACTIVE`, `funded_at = now()`.
4. Insert the `DEPOSIT` ledger legs (`EXTERNAL −total`, `CONTRACT_ESCROW +total`).
5. A replayed webhook finds the contract already `ACTIVE`, does nothing and returns 200. The unique indexes are the second safety net.

**Release (on approve)**: one local transaction
1. Lock the contract row (`PESSIMISTIC_WRITE`); this also serialises release versus refund.
2. Check the milestone is `APPROVED` and `funded − released − refunded >= amount`.
3. Insert three `RELEASE` legs: `CONTRACT_ESCROW −amount`, `USER_WALLET +(amount − fee)`, `PLATFORM_REVENUE +fee`.
4. `contracts.released_paise += amount`; milestone becomes `RELEASED`; if it was the last one, the contract is `COMPLETED`.

**Refund (cancel, or a dispute decided for the client)**
1. Lock the contract row; check `refundable <= funded − released − refunded`.
2. Call the Razorpay Refund API with `razorpay_payment_id` and the amount.
3. Insert `REFUND` legs (`CONTRACT_ESCROW −x`, `EXTERNAL +x`, with the Razorpay refund ID in `reference`); `contracts.refunded_paise += x`.

**Wallet and withdrawal**
- Balance: `SELECT COALESCE(SUM(amount_paise),0) FROM ledger_entries WHERE account_type='USER_WALLET' AND account_id = :userId`
- Withdrawal: `pg_advisory_xact_lock(hashtext(:userId))`, re-check the balance, then insert `USER_WALLET −x` and `EXTERNAL +x` (type `WITHDRAWAL`).

**Split dispute:** one `RELEASE` for the freelancer's part (fee applies) and one `REFUND` for the rest; each is allowed at most once per milestone.

---

## 6. JSONB Shapes (agree on these early)

`milestones.submissions`: appended on each submit and updated on review
```json
[
  { "no": 1, "message": "Mockups ready", "attachments": [{ "type": "LINK", "label": "Figma", "url": "https://..." }],
    "status": "CHANGES_REQUESTED", "feedback": "Add a mobile header", "submittedAt": "2026-12-18T09:00:00Z", "reviewedAt": "2026-12-19T10:00:00Z" },
  { "no": 2, "message": "Updated", "attachments": [], "status": "PENDING_REVIEW", "feedback": null,
    "submittedAt": "2026-12-20T09:00:00Z", "reviewedAt": null }
]
```
`milestones.dispute` (null when none)
```json
{ "raisedBy": "uuid", "reason": "Does not match criteria", "status": "OPEN",
  "resolution": null, "splitToFreelancerPaise": null, "resolvedBy": null, "note": null,
  "createdAt": "2026-12-21T08:00:00Z", "resolvedAt": null }
```
Map both with Hibernate's JSON support (`@JdbcTypeCode(SqlTypes.JSON)`) to typed Java records. Always update them inside the same transaction as the milestone's `status` and `version`.

---

## 7. Integrity Enforced by the Database

| Rule | Mechanism |
|---|---|
| One proposal per freelancer per job | `UNIQUE (job_id, freelancer_id)` |
| One live contract per job (re-hire after cancel allowed) | Partial unique index `uq_contract_live_per_job` |
| Escrow never negative | `chk_escrow_not_negative` on `contracts` |
| A milestone is released at most once | `uq_release_once` |
| A milestone is refunded at most once | `uq_refund_once` |
| A contract is deposited at most once | `uq_deposit_once` and `UNIQUE razorpay_payment_id` |
| Max 3 change-request rounds | `CHECK revision_count BETWEEN 0 AND 3` |
| No duplicate notifications from redelivered events | `UNIQUE (user_id, source_event_id)` |
| Optimistic locking | `version` column on `jobs`, `contracts`, `milestones` |

Enforced in the service layer and tests: milestone amounts sum to `contracts.total_paise`; every `txn_id` sums to zero; status transitions follow the state machines.

---

## 8. Reconciliation Queries (run in tests and in the admin view)

```sql
-- 1. The whole ledger nets to zero
SELECT COALESCE(SUM(amount_paise), 0) FROM ledger_entries;                        -- must be 0

-- 2. Every transaction balances
SELECT txn_id FROM ledger_entries GROUP BY txn_id HAVING SUM(amount_paise) <> 0;  -- must return no rows

-- 3. Contract counters match the ledger
SELECT c.id
FROM contracts c
LEFT JOIN (SELECT account_id, SUM(amount_paise) AS bal
           FROM ledger_entries WHERE account_type = 'CONTRACT_ESCROW'
           GROUP BY account_id) l ON l.account_id = c.id
WHERE c.funded_paise - c.released_paise - c.refunded_paise <> COALESCE(l.bal, 0);  -- must return no rows
```

---

## 9. What You Still Have (nothing core was cut)
Roles and JWT auth · jobs and proposals · hiring with milestones · Razorpay funding with verified webhook · escrow · release with platform fee · refunds · revision rounds · disputes with admin resolution · wallet and simulated withdrawal · real-time chat · live notifications · append-only ledger · concurrency safety.

**Features lost** (all optional): per-token refresh revocation, a dedicated activity-log table, outbox-level event guarantees for notifications.

If your guide's limit is strictly **7**, the only clean cut left is `notifications` (keep live toasts over WebSocket without storing them, so no unread history). I would not cut anything else.

---

## 10. DDL (PostgreSQL)

```sql
-- EscrowHire: 8-table schema (PostgreSQL 16)
-- Logical ownership: users -> user-service | jobs..ledger_entries -> marketplace-service | messages, notifications -> chat-service

CREATE TABLE users (
    id                 UUID PRIMARY KEY,
    email              VARCHAR(254) NOT NULL UNIQUE,
    password_hash      VARCHAR(100) NOT NULL,
    role               VARCHAR(20)  NOT NULL CHECK (role IN ('CLIENT','FREELANCER','ADMIN')),
    display_name       VARCHAR(100) NOT NULL,
    headline           VARCHAR(150),
    bio                TEXT,
    skills             JSONB,
    hourly_rate_paise  BIGINT CHECK (hourly_rate_paise >= 0),
    enabled            BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at         TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE jobs (
    id            UUID PRIMARY KEY,
    client_id     UUID         NOT NULL,                       -- logical ref users.id
    title         VARCHAR(200) NOT NULL,
    description   TEXT         NOT NULL,
    budget_paise  BIGINT       NOT NULL CHECK (budget_paise > 0),
    skills        JSONB,
    deadline      DATE,
    status        VARCHAR(20)  NOT NULL DEFAULT 'OPEN'
                  CHECK (status IN ('OPEN','HIRED','CLOSED','CANCELLED')),
    version       BIGINT       NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX idx_jobs_status_created ON jobs (status, created_at DESC);
CREATE INDEX idx_jobs_client ON jobs (client_id);

CREATE TABLE proposals (
    id             UUID PRIMARY KEY,
    job_id         UUID        NOT NULL REFERENCES jobs(id),
    freelancer_id  UUID        NOT NULL,                      -- logical ref users.id
    cover_letter   TEXT        NOT NULL,
    price_paise    BIGINT      NOT NULL CHECK (price_paise > 0),
    duration_days  INT         NOT NULL CHECK (duration_days > 0),
    status         VARCHAR(20) NOT NULL DEFAULT 'SUBMITTED'
                   CHECK (status IN ('SUBMITTED','ACCEPTED','REJECTED','WITHDRAWN')),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE (job_id, freelancer_id)
);
CREATE INDEX idx_proposals_freelancer ON proposals (freelancer_id);

CREATE TABLE contracts (
    id                   UUID PRIMARY KEY,
    job_id               UUID        NOT NULL REFERENCES jobs(id),
    proposal_id          UUID        NOT NULL UNIQUE REFERENCES proposals(id),
    client_id            UUID        NOT NULL,                -- logical ref users.id
    freelancer_id        UUID        NOT NULL,                -- logical ref users.id
    total_paise          BIGINT      NOT NULL CHECK (total_paise > 0),
    platform_fee_bps     INT         NOT NULL CHECK (platform_fee_bps BETWEEN 0 AND 5000),
    status               VARCHAR(20) NOT NULL DEFAULT 'PENDING_FUNDING'
                         CHECK (status IN ('PENDING_FUNDING','ACTIVE','IN_DISPUTE','COMPLETED','CANCELLED')),
    razorpay_order_id    VARCHAR(40) UNIQUE,
    razorpay_payment_id  VARCHAR(40) UNIQUE,
    funded_paise         BIGINT      NOT NULL DEFAULT 0 CHECK (funded_paise   >= 0),
    released_paise       BIGINT      NOT NULL DEFAULT 0 CHECK (released_paise >= 0),
    refunded_paise       BIGINT      NOT NULL DEFAULT 0 CHECK (refunded_paise >= 0),
    funded_at            TIMESTAMPTZ,
    completed_at         TIMESTAMPTZ,
    cancelled_at         TIMESTAMPTZ,
    version              BIGINT      NOT NULL DEFAULT 0,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at           TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_escrow_not_negative CHECK (funded_paise - released_paise - refunded_paise >= 0)
);
-- one live contract per job (a job can be re-hired after a cancelled contract)
CREATE UNIQUE INDEX uq_contract_live_per_job ON contracts (job_id) WHERE status <> 'CANCELLED';
CREATE INDEX idx_contracts_client ON contracts (client_id, status);
CREATE INDEX idx_contracts_freelancer ON contracts (freelancer_id, status);

CREATE TABLE milestones (
    id                    UUID PRIMARY KEY,
    contract_id           UUID         NOT NULL REFERENCES contracts(id),
    seq_no                INT          NOT NULL CHECK (seq_no BETWEEN 1 AND 10),
    title                 VARCHAR(200) NOT NULL,
    description           TEXT,
    acceptance_criteria   JSONB,
    amount_paise          BIGINT       NOT NULL CHECK (amount_paise > 0),
    due_date              DATE,
    status                VARCHAR(20)  NOT NULL DEFAULT 'PENDING'
                          CHECK (status IN ('PENDING','IN_PROGRESS','SUBMITTED','APPROVED',
                                            'RELEASED','DISPUTED','REFUNDED','CANCELLED')),
    revision_count        INT          NOT NULL DEFAULT 0 CHECK (revision_count BETWEEN 0 AND 3),
    submissions           JSONB        NOT NULL DEFAULT '[]'::jsonb,
    dispute               JSONB,
    submitted_at          TIMESTAMPTZ,
    approved_at           TIMESTAMPTZ,
    released_at           TIMESTAMPTZ,
    version               BIGINT       NOT NULL DEFAULT 0,
    created_at            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at            TIMESTAMPTZ  NOT NULL DEFAULT now(),
    UNIQUE (contract_id, seq_no)
);
-- supports the auto-approval scan
CREATE INDEX idx_milestones_pending_review ON milestones (submitted_at) WHERE status = 'SUBMITTED';
CREATE INDEX idx_milestones_disputed ON milestones (updated_at) WHERE status = 'DISPUTED';

CREATE TABLE ledger_entries (
    id             UUID PRIMARY KEY,
    txn_id         UUID        NOT NULL,
    type           VARCHAR(15) NOT NULL CHECK (type IN ('DEPOSIT','RELEASE','REFUND','WITHDRAWAL')),
    contract_id    UUID        REFERENCES contracts(id),
    milestone_id   UUID        REFERENCES milestones(id),
    account_type   VARCHAR(20) NOT NULL
                   CHECK (account_type IN ('EXTERNAL','CONTRACT_ESCROW','USER_WALLET','PLATFORM_REVENUE')),
    account_id     UUID,
    amount_paise   BIGINT      NOT NULL CHECK (amount_paise <> 0),
    reference      VARCHAR(100),
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT chk_account_id CHECK (account_type NOT IN ('CONTRACT_ESCROW','USER_WALLET') OR account_id IS NOT NULL)
);
CREATE INDEX idx_ledger_txn ON ledger_entries (txn_id);
CREATE INDEX idx_ledger_account ON ledger_entries (account_type, account_id);
CREATE INDEX idx_ledger_contract ON ledger_entries (contract_id, created_at);
-- the escrow leg of a txn identifies the operation: guarantees at-most-once behaviour
CREATE UNIQUE INDEX uq_release_once  ON ledger_entries (milestone_id)
    WHERE type = 'RELEASE' AND account_type = 'CONTRACT_ESCROW' AND milestone_id IS NOT NULL;
CREATE UNIQUE INDEX uq_refund_once   ON ledger_entries (milestone_id)
    WHERE type = 'REFUND'  AND account_type = 'CONTRACT_ESCROW' AND milestone_id IS NOT NULL;
CREATE UNIQUE INDEX uq_deposit_once  ON ledger_entries (contract_id)
    WHERE type = 'DEPOSIT' AND account_type = 'CONTRACT_ESCROW';

CREATE TABLE messages (
    id           UUID PRIMARY KEY,
    contract_id  UUID          NOT NULL,                      -- logical ref contracts.id
    sender_id    UUID          NOT NULL,                      -- logical ref users.id
    body         VARCHAR(2000) NOT NULL CHECK (length(body) > 0),
    sent_at      TIMESTAMPTZ   NOT NULL DEFAULT now()
);
CREATE INDEX idx_messages_contract_sent ON messages (contract_id, sent_at DESC);

CREATE TABLE notifications (
    id               UUID PRIMARY KEY,
    user_id          UUID         NOT NULL,                   -- logical ref users.id
    type             VARCHAR(40)  NOT NULL,
    title            VARCHAR(150) NOT NULL,
    body             VARCHAR(500),
    link             VARCHAR(300),
    is_read          BOOLEAN      NOT NULL DEFAULT FALSE,
    source_event_id  VARCHAR(100),
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT now(),
    UNIQUE (user_id, source_event_id)
);
CREATE INDEX idx_notifications_user ON notifications (user_id, is_read, created_at DESC);
```
