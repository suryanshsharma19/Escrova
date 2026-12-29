# API Reference

Base URL (through the gateway): `https://<host>/api/v1` (local: `http://localhost:8080/api/v1`)
Interactive docs (dev): each service exposes Swagger UI at `/swagger-ui.html`.

> This reference defines the **contract**. The frontend and backend should both build against it. Keep it in sync with the OpenAPI annotations in code.

---

## 1. Conventions

### Authentication
`Authorization: Bearer <accessToken>` on every endpoint except register, login, refresh and the Razorpay webhook.

### Content type
`application/json; charset=utf-8`

### Money
All amounts are **integers in paise**, e.g. `₹10,000` is `1000000`. Field names end in `Paise`.

### IDs and timestamps
IDs are UUID strings. Timestamps are ISO-8601 UTC, e.g. `2026-12-04T10:15:30Z`.

### Pagination
Query: `?page=0&size=20&sort=createdAt,desc`
```json
{ "content": [ ... ], "page": 0, "size": 20, "totalElements": 134, "totalPages": 7 }
```

### Errors (RFC 7807)
```json
{
  "type": "https://escrowhire.dev/problems/invalid-state-transition",
  "title": "Invalid state transition",
  "status": 409,
  "detail": "Milestone is APPROVED and cannot be approved again.",
  "instance": "/api/v1/milestones/6f1c.../approve",
  "timestamp": "2026-12-04T10:15:30Z",
  "traceId": "c0ffee-1234"
}
```
Validation errors add `"errors": [{ "field": "budgetPaise", "message": "must be greater than 0" }]`.

### Status codes
| Code | Meaning |
|---|---|
| 200 / 201 / 204 | Success / created / no content |
| 400 | Malformed request or failed validation |
| 401 | Missing or invalid token |
| 403 | Authenticated but not allowed (wrong role or not the owner) |
| 404 | Not found (also used to hide resources the caller may not see) |
| 409 | Conflict: invalid state transition or duplicate |
| 422 | Business rule violation (e.g. milestone sum mismatch) |
| 429 | Rate limited |
| 502 / 503 | Upstream (e.g. Razorpay) or dependent service unavailable |

### Idempotency
Retry-prone operations (approve, release, funding) are idempotent by design: repeating them returns the original result or a `409`, never a second money movement.

---

## 2. Auth (user-service)

### POST `/auth/register`
```json
{ "email": "client1@escrowhire.test", "password": "Client@123", "displayName": "Asha Rao", "role": "CLIENT" }
```
**201**
```json
{ "id": "5b2e...", "email": "client1@escrowhire.test", "role": "CLIENT" }
```
Errors: `409` email exists, `400` weak password.

### POST `/auth/login`
```json
{ "email": "client1@escrowhire.test", "password": "Client@123" }
```
**200**
```json
{ "accessToken": "eyJ...", "refreshToken": "9f3a...", "expiresInSeconds": 900,
  "user": { "id": "5b2e...", "role": "CLIENT", "displayName": "Asha Rao" } }
```

### POST `/auth/refresh`
`{ "refreshToken": "9f3a..." }` → new access and refresh tokens (the old refresh token is invalidated).

### GET `/users/me` · PUT `/users/me/profile`
```json
{ "displayName": "Ravi K", "headline": "Java & React developer", "bio": "...",
  "skills": ["java", "spring", "react"], "hourlyRatePaise": 80000 }
```

### GET `/users/{id}/public`
Public profile without email.

---

## 3. Jobs and Proposals (core-service)

### POST `/jobs` (CLIENT)
```json
{ "title": "Build a landing page", "description": "Responsive page with contact form...",
  "budgetPaise": 2000000, "skills": ["react", "tailwind"], "deadline": "2027-01-15" }
```
**201** → job with `"status": "OPEN"`.

### GET `/jobs`
Query: `q`, `skill`, `minBudgetPaise`, `maxBudgetPaise`, `page`, `size`, `sort`. Returns a page of open jobs.

### GET `/jobs/{id}` · PATCH `/jobs/{id}/cancel` (owner, status OPEN)

### POST `/jobs/{id}/proposals` (FREELANCER)
```json
{ "coverLetter": "I have built three similar pages...", "pricePaise": 1900000, "durationDays": 14 }
```
Errors: `409` already proposed, `409` job not OPEN.

### GET `/jobs/{id}/proposals` (job owner)
Page of proposals with freelancer summary.

### DELETE `/proposals/{id}` (author, status SUBMITTED): withdraw.

### POST `/proposals/{id}/accept` (job owner): hire
```json
{
  "milestones": [
    { "title": "Design", "description": "Figma mockups",
      "acceptanceCriteria": ["Desktop and mobile", "2 revisions"],
      "amountPaise": 500000, "dueDate": "2026-12-20" },
    { "title": "Build", "description": "React implementation",
      "acceptanceCriteria": ["Responsive", "Source in GitHub"],
      "amountPaise": 1000000, "dueDate": "2027-01-05" },
    { "title": "Deploy", "description": "Hosting and handover",
      "acceptanceCriteria": ["Live URL"],
      "amountPaise": 400000, "dueDate": "2027-01-12" }
  ]
}
```
Rules: 1 to 10 milestones; `sum(amountPaise)` must equal the proposal price. **201**
```json
{ "contractId": "a41c...", "status": "PENDING_FUNDING", "totalPaise": 1900000, "platformFeeBps": 1000 }
```
Errors: `422` sum mismatch, `409` proposal not SUBMITTED.

---

## 4. Contracts and Milestones (core-service)

### GET `/contracts` · query `status`, `role=client|freelancer`
### GET `/contracts/{id}`
```json
{
  "id": "a41c...", "jobId": "77d0...", "clientId": "5b2e...", "freelancerId": "91aa...",
  "status": "ACTIVE", "totalPaise": 1900000, "platformFeeBps": 1000,
  "progress": { "milestonesReleased": 1, "milestonesTotal": 3, "releasedPaise": 500000 },
  "milestones": [
    { "id": "m1...", "seqNo": 1, "title": "Design", "amountPaise": 500000,
      "status": "RELEASED", "revisionCount": 1, "dueDate": "2026-12-20" },
    { "id": "m2...", "seqNo": 2, "title": "Build", "amountPaise": 1000000,
      "status": "SUBMITTED", "revisionCount": 0, "dueDate": "2027-01-05" }
  ]
}
```

### POST `/contracts/{id}/cancel`
Body `{ "reason": "Freelancer unavailable" }`. Triggers refund of unreleased escrow when funded.

### POST `/milestones/{id}/start` (FREELANCER): `IN_PROGRESS`
Allowed only when the contract is `ACTIVE` and previous milestones are not blocking (rule: milestones may run in any order unless the team decides otherwise; default is sequential).

### POST `/milestones/{id}/submissions` (FREELANCER)
```json
{ "message": "Mockups ready, link below.",
  "attachments": [ { "type": "LINK", "label": "Figma", "url": "https://www.figma.com/..." } ] }
```
**201** → `{ "submissionNo": 1, "status": "PENDING_REVIEW" }`; milestone becomes `SUBMITTED`.

### POST `/milestones/{id}/approve` (CLIENT)
No body. **200** `{ "milestoneId": "m1...", "status": "APPROVED" }`.
Money release happens asynchronously; the milestone becomes `RELEASED` after the `funds.released` event. Repeating the call returns `409`.

### POST `/milestones/{id}/request-changes` (CLIENT)
`{ "feedback": "Please add a mobile layout for the header." }` → milestone back to `IN_PROGRESS`; `409` after the 3rd round.

### POST `/milestones/{id}/dispute` (CLIENT or FREELANCER)
`{ "reason": "Deliverable does not match agreed criteria." }` → milestone `DISPUTED`.

### GET `/contracts/{id}/activity`
```json
[ { "type": "MILESTONE_SUBMITTED", "actorId": "91aa...", "at": "2026-12-18T09:00:00Z",
    "metadata": { "milestoneId": "m1...", "submissionNo": 1 } } ]
```

### Milestone statuses
`PENDING` · `IN_PROGRESS` · `SUBMITTED` · `APPROVED` · `RELEASED` · `DISPUTED` · `REFUNDED` · `CANCELLED`

### Contract statuses
`PENDING_FUNDING` · `ACTIVE` · `IN_DISPUTE` · `COMPLETED` · `CANCELLED`

---

## 5. Admin: Disputes (core-service)

### GET `/admin/disputes?status=OPEN` (ADMIN)
### POST `/admin/disputes/{id}/resolve` (ADMIN)
```json
{ "resolution": "SPLIT", "splitToFreelancerPaise": 300000, "note": "Partial delivery accepted." }
```
`resolution` ∈ `RELEASE` | `REFUND` | `SPLIT`. For `SPLIT`, `0 < splitToFreelancerPaise < milestone amount`. The decision is executed by payment-service through the `dispute.resolved` event.

---

## 6. Payments (payment-service)

### POST `/payments/contracts/{contractId}/order` (CLIENT, contract owner)
No body: **the amount is taken from the contract on the server.**
**201**
```json
{ "razorpayOrderId": "order_Nxxxxxxxx", "amountPaise": 1900000, "currency": "INR",
  "keyId": "rzp_test_xxxxxxxx", "contractId": "a41c..." }
```
Pass `razorpayOrderId` and `keyId` to Razorpay Checkout. Errors: `409` contract not `PENDING_FUNDING` or already paid, `502` Razorpay unavailable.

### POST `/payments/verify` (CLIENT, optional)
```json
{ "razorpayOrderId": "order_N...", "razorpayPaymentId": "pay_N...", "razorpaySignature": "abc123..." }
```
Verifies `HMAC_SHA256(orderId + "|" + paymentId, keySecret)`. **Used only for fast UI feedback.** Funding is confirmed by the webhook.

### POST `/webhooks/razorpay` (public, signature-verified)
Headers: `X-Razorpay-Signature`, `X-Razorpay-Event-Id`. Body: Razorpay event JSON (read as **raw bytes** for signature verification).
- `200` valid and processed, or duplicate (ignored).
- `400` invalid signature (no state change).
Handled events: `payment.captured` / `order.paid`, `refund.processed`, `refund.failed`, `payment.failed`.

### GET `/wallet` (FREELANCER)
```json
{ "balancePaise": 450000,
  "transactions": [ { "type": "RELEASE", "amountPaise": 450000, "milestoneId": "m1...", "at": "2026-12-19T12:00:00Z" } ] }
```

### POST `/wallet/withdrawals` (FREELANCER)
`{ "amountPaise": 200000 }` → `201` `{ "id": "...", "status": "PROCESSED" }` (simulated). `422` if above balance.

### GET `/admin/ledger?contractId=&from=&to=` (ADMIN)
Returns ledger entries and `{ "reconciliationTotalPaise": 0 }`.

---

## 7. Chat and Notifications (chat-service)

### REST
| Method | Path | Description |
|---|---|---|
| GET | `/conversations/by-contract/{contractId}/messages?page=&size=` | History (newest first), parties only |
| GET | `/notifications?unread=true` | My notifications |
| POST | `/notifications/{id}/read` | Mark read |
| POST | `/notifications/read-all` | Mark all read |

### WebSocket (STOMP over SockJS)
Endpoint: `/ws` (via Nginx/gateway with upgrade headers).

**Connect:** send the JWT in the STOMP `CONNECT` frame header: `Authorization: Bearer <token>`.

| Direction | Destination | Payload |
|---|---|---|
| Client → server | `/app/chat.send` | `{ "contractId": "a41c...", "text": "Hello!" }` |
| Server → client | `/topic/contract.{contractId}` | `{ "id": "...", "senderId": "...", "text": "Hello!", "sentAt": "..." }` |
| Server → client | `/user/queue/notifications` | `{ "id": "...", "type": "FUNDS_RELEASED", "title": "Payment released", "body": "₹4,500 added to your wallet", "link": "/contracts/a41c..." }` |

Subscribing to a contract topic you are not a party to is rejected.

### Notification types
`PROPOSAL_RECEIVED` · `PROPOSAL_ACCEPTED` · `CONTRACT_FUNDED` · `MILESTONE_SUBMITTED` · `CHANGES_REQUESTED` · `MILESTONE_APPROVED` · `FUNDS_RELEASED` · `REFUND_PROCESSED` · `DISPUTE_RAISED` · `DISPUTE_RESOLVED`

---

## 8. Internal Events (RabbitMQ)

Exchange: `escrowhire.events` (topic). Envelope for every event:
```json
{ "eventId": "uuid", "type": "milestone.approved", "occurredAt": "2026-12-19T12:00:00Z",
  "traceId": "c0ffee-1234", "payload": { ... } }
```

| Routing key | Producer | Consumers | Payload fields |
|---|---|---|---|
| `proposal.received` | core | chat | jobId, proposalId, clientId |
| `contract.created` | core | chat, payment | contractId, clientId, freelancerId, totalPaise |
| `contract.funded` | payment | core, chat | contractId, paymentId, amountPaise |
| `milestone.submitted` | core | chat | contractId, milestoneId, clientId |
| `milestone.changes_requested` | core | chat | contractId, milestoneId, freelancerId |
| `milestone.approved` | core | payment | contractId, milestoneId, amountPaise, freelancerId, platformFeeBps |
| `funds.released` | payment | core, chat | contractId, milestoneId, payoutPaise, feePaise |
| `contract.cancelled` | core | payment | contractId, refundMode |
| `refund.processed` | payment | core, chat | contractId, refundId, amountPaise |
| `dispute.raised` | core | chat | contractId, milestoneId, raisedBy |
| `dispute.resolved` | core | payment | disputeId, milestoneId, resolution, splitToFreelancerPaise |

Consumers must be **idempotent** (dedupe on `eventId` or on business keys). Failed messages go to `<queue>.dlq` after limited retries.

---

## 9. Role and Ownership Matrix (enforced server-side)

| Endpoint group | CLIENT | FREELANCER | ADMIN | Extra ownership rule |
|---|:--:|:--:|:--:|---|
| Create job | ✔ | | | n/a |
| Send proposal | | ✔ | | One per job |
| Accept proposal | ✔ | | | Must own the job |
| Fund contract | ✔ | | | Must be the contract's client |
| Submit work | | ✔ | | Must be the contract's freelancer |
| Approve / request changes | ✔ | | | Must be the contract's client |
| Dispute | ✔ | ✔ | | Must be a party |
| Resolve dispute | | | ✔ | n/a |
| Wallet | | ✔ | | Own wallet only |
| Ledger | | | ✔ | n/a |
