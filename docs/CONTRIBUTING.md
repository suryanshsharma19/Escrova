# Contributing to EscrowHire

This guide keeps a two-person team consistent. Read it once, then follow it.

## 1. Branching
- `main` is always deployable and **protected** (pull request, 1 approving review, passing CI).
- Create short-lived branches from `main`:
  - `feat/<service>-<topic>`, e.g. `feat/payment-webhook-verification`
  - `fix/<service>-<topic>`
  - `docs/<topic>`, `chore/<topic>`, `test/<topic>`

## 2. Commits (Conventional Commits)
```
<type>(<scope>): <short summary in the imperative>

feat(core): add milestone state machine
fix(payment): ignore duplicate webhook events
docs(api): document dispute endpoints
test(payment): add parallel release test
```
Types: `feat`, `fix`, `docs`, `test`, `refactor`, `chore`, `ci`, `build`.

## 3. Pull Requests
- Keep them small (under about 400 changed lines).
- Fill in the template: what changed, why, how it was tested, screenshots for UI changes.
- The **other developer reviews within one working day.** Review for correctness, tests, security (authorisation and ownership checks), and clarity.
- Squash-merge, then delete the branch.

## 4. Code Standards

### Backend (Java)
- Format with the project's Spotless/Checkstyle configuration; the build fails on violations.
- Constructor injection only; no field injection.
- Layers: `controller` (thin) → `service` (business logic, `@Transactional`) → `repository`. Controllers never call repositories.
- **Entities never leave the service layer.** Use DTO records and MapStruct mappers.
- **State transitions happen only through domain methods** (e.g. `milestone.approve()`), which throw on illegal transitions.
- Money is `long` paise. Never `double` or `float`.
- Validate every request DTO (`@Valid`). Enforce **both** role checks and **ownership checks**.
- Errors: throw domain exceptions; the global `@ControllerAdvice` converts them to RFC 7807 responses.
- Never log secrets, tokens, passwords or full payloads of webhooks containing personal data.
- Database changes only via **Flyway migrations**; never edit an applied migration, add a new one.

### Frontend (React + TypeScript)
- Feature-folder structure under `src/features/<feature>`.
- All HTTP calls go through the typed `src/api` layer; no `fetch` or `axios` in components.
- Server state with TanStack Query; keep global client state minimal.
- Never trust the UI for business rules; the backend enforces them.
- ESLint and Prettier must pass.

## 5. Definition of Done
A task is done when:
1. The PR is merged to `main` after review.
2. Unit and/or integration tests exist and pass.
3. The endpoint is documented (OpenAPI annotations) and in the Postman/Bruno collection.
4. There are no new lint, security or compiler warnings.
5. It works under `docker compose up`, not only in the IDE.
6. Relevant docs are updated (`docs/`, README, ADR if a decision was made).

## 6. Architecture Decisions
When you make a significant design choice, add `docs/adr/NNN-title.md` using `docs/adr/000-template.md`.

## 7. Security Reminders
- Never commit secrets. `.env` is git-ignored; update `.env.example` for new variables.
- Report anything suspicious in a payment or ledger flow immediately; these are the highest-risk areas.

## 8. Local Quality Checklist (before opening a PR)
```bash
cd backend && mvn -B verify
cd frontend && npm run lint && npm test && npm run build
```
