# 4B

A ride-hailing platform for Cairo: Flutter rider and driver apps, a Next.js admin dashboard and trip-sharing page, and a Supabase backend. It is a portfolio project built to production standards, and it must not carry real passengers yet.

Phone sign-in, profiles and staff sign-in exist so far. Nobody can request a trip yet. See the [roadmap](docs/ROADMAP.md) for progress and the [architecture](docs/ARCHITECTURE.md) for the design.

## Requirements

- Flutter 3.50.3 with the Android SDK, and an Android phone with USB debugging on
- Node.js 22 and pnpm 10.29.3
- Docker Desktop

## Set up

```sh
pnpm install --frozen-lockfile
flutter pub get --enforce-lockfile
pnpm db:start
```

The first `pnpm db:start` downloads several container images. It also creates local-only secrets in `supabase/.env` and `supabase/functions/.env`, and writes the local address and publishable key to `.env.dev.json` and `apps/admin/.env.local`. Git ignores them all.

## Run

```sh
adb reverse tcp:54321 tcp:54321     # lets the phone reach the local stack over USB
cd apps/rider && flutter run --dart-define-from-file=../../.env.dev.json   # or apps/driver
pnpm --filter @4b/admin dev         # or @4b/share; http://localhost:3000
```

**Sign in to an app:** no message is sent yet, so use a test number: `010000` followed by any 5 digits, with the code `123456`. Test numbers work only where `OTP_TEST_PREFIX` and `OTP_TEST_CODE` are set. Repeat `adb reverse` after reconnecting the phone.

**Sign in to the admin site:** run `pnpm staff:add you@example.test super_admin`, which prints a password, then scan the QR code with an authenticator app.

Docker Desktop must be open for all of this. After closing Docker or restarting the computer, run `pnpm db:stop && pnpm db:start`, because `db:start` alone can leave the function that issues sign-in codes stopped. Your local data is kept.

Supabase Studio runs at http://127.0.0.1:54323 while the local stack is up.

## Check

```sh
flutter analyze
dart run tool/check_repo.dart       # import rules and exact versions
cd apps/rider && flutter test       # run in each app and package; core and domain use dart test
cd apps/rider && flutter test integration_test --flavor dev --dart-define-from-file=../../.env.dev.json   # needs a phone and `adb reverse`

pnpm db:reset && pnpm db:test && pnpm db:advisors && pnpm db:api-test
pnpm functions:test
pnpm web:check && pnpm web:test && pnpm web:build && pnpm web:smoke
pnpm exec playwright install chromium   # once
pnpm admin:test                     # needs the local stack and a built admin site

sh tool/scan.sh secrets             # needs Docker; use Git Bash on Windows
sh tool/scan.sh dependencies
```

[CI](.github/workflows/ci.yml) runs all of these on every pull request.
