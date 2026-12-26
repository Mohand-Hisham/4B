# 4B

Ride-hailing platform for Cairo: Flutter rider and driver apps, Next.js admin, Supabase backend. Status: design approved on 2026-12-26. Phase 0 has not started; wait for the go-ahead.

Read before working: [PRD](docs/PRD.md), [ARCHITECTURE](docs/ARCHITECTURE.md), [DATABASE](docs/DATABASE.md), [SECURITY](docs/SECURITY.md), [TEST_PLAN](docs/TEST_PLAN.md), [ROADMAP](docs/ROADMAP.md).

## Workflow

- Repository: https://github.com/Mohand-Hisham/4B. It is public, so never commit secrets, personal data or real user data.
- Build one roadmap phase at a time, on its own branch. Stop for approval after each.
- A phase is done only when its acceptance tests pass and the real output has been shown.
- Never merge a pull request unless all CI checks pass. Phase 0 also sets up GitHub branch protection to enforce this. Always check the results on the latest commit before every merge. Pending, skipped, cancelled or missing checks do not count as passing.
- Never skip, delete or weaken a test to make it pass.
- Never say something works unless you ran it. State what is mocked, missing or untested.
- If code must differ from the docs, update the docs in the same pull request and say so.
- Ask before creating cloud resources, spending money, or changing staging or production.

## Rules that must not be broken

- Trip status changes only through the server state machine. Clients never write to tables.
- Fares, matching, commission and roles are decided on the server.
- Accepting a trip is one transaction with a row lock. Lock order: trip, driver, balance.
- Trip, transition and payment requests need an idempotency key.
- Money is `numeric(12,2)` EGP in Postgres, text in the API and a decimal type in the apps. Never use `double` or a JavaScript `number`.
- Ledger, trip events and audit log are append-only.
- Every table is in `app` with RLS and isolation tests. Only `api` is exposed. Grants are explicit.
- Never use `user_metadata` for authorization.
- Riders see driver location only during their active trip.
- No secrets in code, git, logs or chat. Never log codes, tokens, phone numbers, chat text or coordinates.

## Code

- Feature-first: `presentation`, `application`, `domain`. `domain` imports neither Flutter nor Supabase.
- Riverpod for state, go_router for navigation.
- All user-facing text goes in `packages/l10n`, in Arabic and English. Use start/end, not left/right.
- Merged migrations are never edited. Add a new one.
- Branding and copy are original. Never copy another ride-hailing app.

## Versions

Check the current docs before using Supabase, Google Maps or store APIs. Supabase CLI v3 targets the local stack unless given `--remote`.

## Commands

None yet. Phase 0 adds tested commands here.
