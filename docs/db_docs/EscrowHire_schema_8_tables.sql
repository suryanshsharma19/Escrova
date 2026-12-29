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
