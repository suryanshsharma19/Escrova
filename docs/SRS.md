# Software Requirements Specification (SRS)
**Project:** EscrowHire, a freelance marketplace with milestone-based escrow
**Version:** 1.0 | **Status:** Draft for approval | **Date:** 4 December 2026

## Revision History
| Version | Date | Author | Description |
|---|---|---|---|
| 1.0 | 2026-12-04 | Project team | Initial specification |

---

## 1. Introduction

### 1.1 Purpose
This document specifies the functional and non-functional requirements of EscrowHire. It is intended for the development team, evaluators and anyone maintaining the system.

### 1.2 Scope
EscrowHire lets clients hire freelancers and pay them securely. Client funds are held in a software-modelled escrow and released per milestone upon client approval. The system provides job posting, proposals, contracts, milestone tracking, payments through Razorpay (test mode), real-time chat and notifications, and admin dispute resolution.

Out of scope: real bank payouts, KYC, multi-currency, tax invoicing, native mobile apps, video calls.

### 1.3 Definitions
| Term | Definition |
|---|---|
| Escrow | Funds held by the platform until milestone conditions are met |
| Milestone | A portion of work with its own deliverable, acceptance criteria and amount |
| Ledger | Append-only record of all money movements |
| Paise | 1/100 of a rupee; unit for all stored amounts |
| Webhook | Server-to-server HTTP callback from Razorpay |

### 1.4 References
- [Architecture Blueprint](architecture.md)
- [API Reference](api-reference.md)
- Razorpay API documentation (Orders, Payments, Refunds, Webhooks)

---

## 2. Overall Description

### 2.1 Product Perspective
A web application composed of a React single-page frontend and four Spring Boot microservices behind an API gateway, integrating with Razorpay as an external payment provider and RabbitMQ for asynchronous events.

### 2.2 User Classes
| Class | Characteristics |
|---|---|
| Client | Posts work, pays and approves; non-technical |
| Freelancer | Delivers work and gets paid |
| Admin | Trusted operator; resolves disputes; views ledger |

### 2.3 Operating Environment
Modern desktop and mobile browsers (current Chrome, Firefox, Edge, Safari). Server side: Linux containers running on Docker.

### 2.4 Design and Implementation Constraints
- Java 21 and Spring Boot 3.x; React with TypeScript.
- PostgreSQL; schema changes only via Flyway.
- Razorpay test mode only.
- Delivered within 4 weeks by a team of two.

### 2.5 Assumptions and Dependencies
- Razorpay test API and webhooks are available.
- A public HTTPS URL (or tunnel) is available for webhook delivery.
- Users have a valid email address and a modern browser.

---

## 3. Functional Requirements
Priority: **M**ust, **S**hould, **C**ould. Each requirement is testable; the acceptance criteria below are the basis for test cases.

### 3.1 Authentication and Profiles
| ID | Requirement | Pri | Acceptance criteria |
|---|---|---|---|
| FR-A1 | Register with email, password and role | M | Duplicate email rejected; password stored as BCrypt hash; roles limited to CLIENT or FREELANCER at self-registration |
| FR-A2 | Login returns access and refresh tokens | M | Wrong credentials return 401; access token expires in about 15 minutes |
| FR-A3 | Freelancer profile (headline, skills, rate, bio) | S | Editable by owner only; public view hides email |
| FR-A4 | Refresh-token rotation and logout | S | Used refresh token cannot be reused |
| FR-A5 | Email verification | C | n/a |

### 3.2 Jobs and Proposals
| ID | Requirement | Pri | Acceptance criteria |
|---|---|---|---|
| FR-J1 | Client creates a job | M | Title, description, budget (> 0), deadline validated |
| FR-J2 | List and filter open jobs, paginated | M | Filter by skill, budget range, keyword; default page size 20 |
| FR-J3 | One proposal per freelancer per job | M | Second proposal returns 409 |
| FR-J4 | Client accepts a proposal | M | Contract created; other proposals set to REJECTED; job becomes HIRED; operation is atomic |
| FR-J5 | Withdraw proposal before acceptance | S | Only the author; only while SUBMITTED |
| FR-J6 | Cancel an unhired job | S | Only the owner; only while OPEN |

### 3.3 Contracts and Milestones
| ID | Requirement | Pri | Acceptance criteria |
|---|---|---|---|
| FR-C1 | Contract has 1 to 10 milestones whose amounts sum to the contract total | M | Mismatch rejected with 422 |
| FR-C2 | Contract is `PENDING_FUNDING` until funded | M | Milestones cannot be started before funding |
| FR-C3 | Freelancer submits work (message plus links/files) | M | Only on `IN_PROGRESS` milestones of own contract |
| FR-C4 | Client approves, requests changes, or disputes | M | Only on `SUBMITTED`; request-changes requires feedback text |
| FR-C5 | Maximum 3 change-request rounds per milestone | S | The 4th request is rejected; only approve or dispute allowed |
| FR-C6 | Activity timeline per contract | S | Every state change recorded with actor and time |
| FR-C7 | Auto-approve after 7 days of client silence | S | Scheduled job approves and triggers release |
| FR-C8 | Cancel contract with refund of unreleased escrow | S | Released milestones not reversed |
| FR-C9 | File upload for deliverables | C | Size and type limits enforced |

### 3.4 Payments
| ID | Requirement | Pri | Acceptance criteria |
|---|---|---|---|
| FR-P1 | Client pays the full contract amount via Razorpay Checkout | M | Order amount taken from the contract on the server |
| FR-P2 | Funding confirmed only by a verified webhook | M | Invalid signature returns 400 and changes nothing; duplicate events are ignored |
| FR-P3 | Approved milestone releases funds minus platform fee | M | `payout + fee = milestone amount`; exactly one release per milestone |
| FR-P4 | Append-only ledger of all movements | M | Rows never updated or deleted; each transaction sums to zero |
| FR-P5 | Refund of unreleased amount via Razorpay | M | Refund larger than escrow balance rejected |
| FR-P6 | Wallet view and simulated withdrawal | S | Withdrawal cannot exceed wallet balance |
| FR-P7 | Admin ledger and reconciliation view | S | Reconciliation returns a total of 0 |

### 3.5 Chat and Notifications
| ID | Requirement | Pri | Acceptance criteria |
|---|---|---|---|
| FR-N1 | Real-time chat per contract | M | Only the two parties can subscribe or send; message delivered in under 1 second on LAN |
| FR-N2 | Persistent, paginated chat history | M | Messages ordered by time |
| FR-N3 | Live notifications for key events | M | Proposal, hire, funded, submitted, changes requested, approved, released, dispute |
| FR-N4 | Unread count and mark as read | S | n/a |
| FR-N5 | Typing indicator, online status | C | n/a |

### 3.6 Disputes and Administration
| ID | Requirement | Pri | Acceptance criteria |
|---|---|---|---|
| FR-D1 | Either party raises a dispute on a milestone | S | Milestone frozen: no approve, release or refund until resolved |
| FR-D2 | Admin resolves: RELEASE, REFUND or SPLIT | S | Split amount ≤ milestone amount; decision recorded with admin ID |
| FR-D3 | Admin dashboard | C | n/a |

---

## 4. External Interface Requirements

### 4.1 User Interface
Responsive web UI with role-based navigation, clear status badges for jobs, contracts and milestones, live updates without page reload, and accessible form validation messages.

### 4.2 Software Interfaces
| Interface | Description |
|---|---|
| Razorpay Orders and Checkout | Create payment orders; client-side checkout |
| Razorpay Webhooks | `payment.captured` / `order.paid`, `refund.processed`; HMAC-SHA256 signature in `X-Razorpay-Signature` |
| Razorpay Refunds | Full and partial refunds on a payment ID |
| RabbitMQ | Topic exchange `escrowhire.events` for inter-service events |
| PostgreSQL | One schema per service |

### 4.3 Communication Interfaces
HTTPS (REST/JSON), WebSocket with STOMP over SockJS, AMQP between services.

---

## 5. Non-Functional Requirements

| ID | Category | Requirement |
|---|---|---|
| NFR-1 | Correctness | No double release or double deposit under duplicate or concurrent requests |
| NFR-2 | Performance | p95 under 500 ms for read endpoints at 100 concurrent users (demo VM) |
| NFR-3 | Availability | Automatic container restarts; no event loss when a service is temporarily down |
| NFR-4 | Security | OWASP Top 10 mitigations, BCrypt, HTTPS, secrets via environment, signature-verified webhooks |
| NFR-5 | Auditability | Every state change and money movement traceable with actor and timestamp |
| NFR-6 | Maintainability | Layered code; 70% or more coverage on domain/service code; CI enforced |
| NFR-7 | Usability | Works on screen widths from 360 px |
| NFR-8 | Portability | Entire system starts with `docker compose up` |
| NFR-9 | Documentation | OpenAPI per service; setup in under 15 minutes |

---

## 6. Business Rules
1. Currency is INR; all amounts are integer paise.
2. Platform fee defaults to 10% (1000 bps), fixed per contract at creation.
3. `fee = round(amount × fee_bps / 10000)`; freelancer receives `amount − fee`.
4. A contract's milestone amounts must sum exactly to its total.
5. A contract is funded in full before any work starts.
6. A milestone can be released at most once.
7. Escrow and wallet balances can never be negative.
8. A disputed milestone is frozen until an admin resolves it.
9. A client has 7 days to respond to a submission before auto-approval.
10. Maximum 3 change-request rounds per milestone.

## 7. Data Requirements
See [architecture.md §7](architecture.md#7-database-design) for the logical data model, ledger design and ERD.

## 8. Traceability (summary)
| Requirement group | Design section | Test section |
|---|---|---|
| FR-A | Architecture §11 | Testing guide §3.1 |
| FR-J / FR-C | Architecture §6 | Testing guide §3.2 |
| FR-P | Architecture §9, §10 | Testing guide §3.3, §4 |
| FR-N | Architecture §5.5 | Testing guide §3.4 |
| NFR-1 | Architecture §10 | Testing guide §4 |

## 9. Acceptance
The project is accepted when all **Must** requirements pass their acceptance criteria in a deployed environment, the concurrency tests pass, and the documentation set is complete.
