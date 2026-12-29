# Testing Guide

## 1. Strategy
| Level | Purpose | Tools |
|---|---|---|
| Unit | Domain rules, state machines, fee maths, validators | JUnit 5, Mockito, AssertJ |
| Repository/slice | Queries, constraints, locking | `@DataJpaTest` + Testcontainers (PostgreSQL) |
| Web slice | Validation, status codes, security rules | `@WebMvcTest`, MockMvc |
| Integration | Service + DB + RabbitMQ | `@SpringBootTest` + Testcontainers |
| Concurrency | Race conditions and idempotency | `ExecutorService`, `CountDownLatch` |
| End-to-end | Full journey through the gateway | Docker Compose + Postman/Newman or Playwright |
| Load | Throughput and latency | k6 |
| Frontend | Components and key flows | Vitest, React Testing Library |

Targets: **70% or more line coverage on `domain` and `service` packages**, every business rule in the SRS covered by at least one test.

## 2. Running Tests
```bash
# backend (Docker must be running for Testcontainers)
cd backend && mvn -B verify
mvn -pl payment-service -am verify          # one service
# coverage report: backend/<service>/target/site/jacoco/index.html

# frontend
cd frontend && npm test && npm run lint

# end-to-end (stack running via docker compose up -d)
newman run docs/api/escrowhire.postman_collection.json -e docs/api/local.postman_environment.json

# load
k6 run load-tests/read-endpoints.js
```

## 3. Test Cases by Area

### 3.1 Authentication and authorisation
| ID | Scenario | Expected |
|---|---|---|
| T-A1 | Register with an existing email | 409 |
| T-A2 | Login with a wrong password | 401, no token |
| T-A3 | Call a protected endpoint with no or expired token | 401 |
| T-A4 | Freelancer calls a client-only endpoint | 403 |
| T-A5 | **IDOR:** client B approves client A's milestone | 403 or 404; no state change |
| T-A6 | Client-supplied `X-User-Id` header at the gateway | Stripped and ignored |
| T-A7 | Reuse of a rotated refresh token | 401 |

### 3.2 Jobs, contracts and milestones
| ID | Scenario | Expected |
|---|---|---|
| T-J1 | Second proposal by the same freelancer | 409 |
| T-J2 | Accept proposal | Contract created; other proposals REJECTED; job HIRED (atomic) |
| T-J3 | Milestone sum ≠ proposal price | 422 |
| T-C1 | Start a milestone while the contract is `PENDING_FUNDING` | 409 |
| T-C2 | Every illegal milestone transition (full matrix) | 409 |
| T-C3 | 4th change request | Rejected |
| T-C4 | Auto-approval after 7 days (clock mocked) | Approved once, release triggered |
| T-C5 | Dispute freezes the milestone | Approve and release rejected until resolved |

### 3.3 Payments and ledger
| ID | Scenario | Expected |
|---|---|---|
| T-P1 | Create order | Amount equals the contract total (client cannot override) |
| T-P2 | Valid webhook | Contract funded; one `DEPOSIT` transaction |
| T-P3 | **Forged webhook** (bad signature) | 400; no state change |
| T-P4 | **Same webhook replayed 10 times** | Exactly one `DEPOSIT` |
| T-P5 | Fee maths for many amounts, including odd paise | `fee + payout = amount` always |
| T-P6 | Release | 3 ledger rows summing to 0; wallet credited |
| T-P7 | Release a milestone twice (sequential) | Second rejected/ignored |
| T-P8 | Refund larger than escrow | Rejected |
| T-P9 | Partial refund after one release | Only unreleased amount refunded |
| T-P10 | Withdrawal above wallet balance | 422 |
| T-P11 | Reconciliation after a full scenario | Sum of all rows is 0; no negative escrow/wallet |
| T-P12 | Same event delivered twice to payment-service | Single effect |

### 3.4 Chat and notifications
| ID | Scenario | Expected |
|---|---|---|
| T-N1 | Party sends a message | Both parties receive it; persisted |
| T-N2 | Non-party subscribes to a contract topic | Rejected |
| T-N3 | Connect with an invalid JWT | Connection refused |
| T-N4 | Milestone submitted | Client gets a live notification |
| T-N5 | History pagination | Correct ordering and page size |

## 4. Concurrency Proofs (must exist and pass)

**Parallel approvals**
```java
@Test
void twentyParallelApprovals_createExactlyOneRelease() throws Exception {
    int threads = 20;
    ExecutorService pool = Executors.newFixedThreadPool(threads);
    CountDownLatch ready = new CountDownLatch(threads);
    CountDownLatch go = new CountDownLatch(1);
    List<Future<Integer>> results = new ArrayList<>();

    for (int i = 0; i < threads; i++) {
        results.add(pool.submit(() -> {
            ready.countDown();
            go.await();
            return approveMilestoneAndReturnStatus(milestoneId);   // HTTP/service call
        }));
    }
    ready.await();
    go.countDown();
    for (Future<Integer> f : results) f.get(10, TimeUnit.SECONDS);

    assertThat(ledgerRepository.countReleasesForMilestone(milestoneId)).isEqualTo(1);
    assertThat(escrowBalance(contractId)).isEqualTo(initialEscrow - milestoneAmount);
}
```

**Replayed webhook**: post the same signed body 10 times (in parallel); assert exactly one `DEPOSIT` transaction and one `contract.funded` event.

**Release versus refund race**: run both simultaneously on the same contract; assert escrow ≥ 0 and the sum of released plus refunded never exceeds the deposit.

## 5. Webhook Testing Without Razorpay
Compute the signature the same way Razorpay does (HMAC-SHA256 of the raw body with the webhook secret) and send the request yourself:
```bash
BODY='{"event":"payment.captured","payload":{...}}'
SIG=$(printf '%s' "$BODY" | openssl dgst -sha256 -hmac "$RAZORPAY_WEBHOOK_SECRET" | sed 's/^.* //')
curl -X POST http://localhost:8080/api/v1/webhooks/razorpay \
  -H "Content-Type: application/json" \
  -H "X-Razorpay-Signature: $SIG" \
  -H "X-Razorpay-Event-Id: evt_test_001" \
  --data "$BODY"
```
Re-send the same command to test idempotency; change one character in the body without recomputing `SIG` to test rejection.

## 6. Load Test (k6)
Scenarios: (1) browse jobs at 100 virtual users for 2 minutes; (2) login plus view contract at 50 VUs; (3) approve flow on prepared milestones at low volume to check correctness under load.
Thresholds in the script:
```js
export const options = {
  thresholds: { http_req_failed: ['rate<0.01'], http_req_duration: ['p(95)<500'] },
};
```
Record the results (date, VM size, numbers) in the README as evidence for NFR-2.

## 7. Manual Test Checklist (before every demo)
- [ ] Register client, freelancer, admin (seeded)
- [ ] Post job, propose, hire
- [ ] Pay with a test card; contract flips to Active live
- [ ] Submit, request changes, resubmit, approve; wallet updates; fee correct
- [ ] Chat in both directions; notification bell updates
- [ ] Dispute and admin resolve (release, refund and split)
- [ ] Cancel with refund
- [ ] Ledger reconciliation = 0
- [ ] Mobile width layout (360 px)
- [ ] Logout and token expiry behave correctly

## 8. Defect Handling
Bugs are logged as GitHub Issues with: steps to reproduce, expected versus actual, logs with `traceId`, and severity (blocker: money or security; major; minor). Money, ledger and security defects are always fixed before any feature work.

## 9. Exit Criteria
- All Must-requirement tests pass in CI and in the deployed environment.
- Concurrency tests (§4) pass consistently (run them 5 times in a row).
- No open blocker or major defects.
- Coverage targets met; load-test results recorded.
