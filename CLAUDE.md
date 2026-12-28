# 4B

Ride-hailing platform for Cairo: Flutter rider and driver apps, Next.js admin, Supabase backend. Status: Phase 1 (identity) is built on `phase-1-identity` and approved, but not merged. Phase 1.5 (the Figma design on the Phase 0 and 1 screens) is built on `phase-1-5-design` and approved, but not merged. Phase 2 (driver onboarding) is built on `phase-2-driver-onboarding` and approved, but not merged. Phase 3 (maps and fares) is built on `phase-3-maps-and-fares` and approved, but not merged. Phase 4 (the trip engine) is built on `phase-4-trip-engine` and approved, but not merged. Phase 5 has not started; wait for the go-ahead.

Read before working: [PRD](docs/PRD.md), [DESIGN](docs/DESIGN.md), [ARCHITECTURE](docs/ARCHITECTURE.md), [DATABASE](docs/DATABASE.md), [SECURITY](docs/SECURITY.md), [TEST_PLAN](docs/TEST_PLAN.md), [ROADMAP](docs/ROADMAP.md).

## Workflow

- Repository: https://github.com/Mohand-Hisham/4B. It is public, so never commit secrets, personal data or real user data.
- Build one roadmap phase at a time, on its own branch. Stop for approval after each.
- A phase is done only when its acceptance tests pass and the real output has been shown.
- Never merge a pull request unless all CI checks pass. GitHub branch protection must require the `All checks` job; [ROADMAP](docs/ROADMAP.md) records whether it is on. Always check the results on the latest commit before every merge. Pending, skipped, cancelled or missing checks do not count as passing.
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

## Mobile design

- [DESIGN](docs/DESIGN.md) records the Figma design: colours, type, spacing, components, and which phase builds each screen. The frames are in `docs/design`.
- Before building or changing a screen, open its frame there. Never guess a value.
- Use colour roles, never palette values.
- Leave out rows, buttons and claims for features that aren't built yet.
- Put design values in `packages/design_system` and use them from there. No raw colours, sizes or text styles in features.
- The docs decide behaviour, security and scope. If a frame conflicts with them, or a screen or state has no frame, ask.
- A frame never overrides QLT-1: 48 dp tap targets, 200% text, RTL and screen readers.

## Code

- Maps don't use Google. Only `packages/maps` knows the map library, and only `supabase/functions/_shared` knows the map service, whose key stays on the server.
- Feature-first: `presentation`, `application`, `domain`. `domain` imports neither Flutter nor Supabase.
- Riverpod for state, go_router for navigation.
- All user-facing text goes in `packages/l10n`, in Arabic and English. Use start/end, not left/right.
- Merged migrations are never edited. Add a new one.
- Branding and copy are original. Never copy another ride-hailing app.

## Versions

Check the current docs before using Supabase, MapLibre, Geoapify or store APIs. Supabase CLI v3 targets the local stack unless given `--remote`.

## Commands

Run from the repository root. Setup and app commands are in [README](README.md).

- Dart: `flutter analyze`, `dart format .`, `dart run tool/check_repo.dart`. Run `flutter test` inside each app or package, and `dart test` in the root, `packages/core` and `packages/domain`.
- Text: edit the `.arb` files, then run `flutter gen-l10n` in `packages/l10n` and commit the result.
- Database: `pnpm db:start`, `pnpm db:reset`, `pnpm db:test`, `pnpm db:advisors`, `pnpm db:api-test`.
- Edge Functions: `pnpm functions:test`. After a database change, run `pnpm db:types` and commit the result.
- Trips: `pnpm trip:simulate` plays two trips on the local stack and prints each step.
- `pnpm db:test` needs a database without other data: run `pnpm db:reset` first, which deletes local data.
- Staff account on the local stack: `pnpm staff:add <email> <role>`.
- Device tests use a real phone, not an emulator: see [README](README.md).
- New migration: `pnpm supabase migration new <name> < /dev/null` in Bash. Without the redirect it waits for input.
- Web: `pnpm web:check`, `pnpm web:test`, `pnpm web:build`, `pnpm web:smoke`. With the local stack up: `pnpm admin:test`.
- Scans: `sh tool/scan.sh secrets`, `sh tool/scan.sh dependencies`, `sh tool/scan.sh app <file.apk>`.
