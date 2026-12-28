# 4B

A ride-hailing platform for Cairo: Flutter rider and driver apps, a Next.js admin dashboard and trip-sharing page, and a Supabase backend. It is a portfolio project built to production standards, and it must not carry real passengers yet.

Phone sign-in, profiles, staff sign-in, driver onboarding, place search, saved places and prices for riders, and the server side of trips exist so far. The apps can't request a trip yet. See the [roadmap](docs/ROADMAP.md) for progress and the [architecture](docs/ARCHITECTURE.md) for the design.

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

### Maps

The map comes from [OpenFreeMap](https://openfreemap.org) and needs no key, only an internet connection on the phone. Search, addresses and routes come from an Edge Function, set in `supabase/functions/.env`:

- **Made-up places:** `MAPS_PROVIDER=fake`. A new checkout starts with this. It knows Tahrir Square, Tahrir Street, Road 9, City Stars and Ain Sokhna, and needs no account.
- **Real places:** delete that line and add `GEOAPIFY_KEY=` with a key from [Geoapify](https://www.geoapify.com). The free plan has 3,000 credits a day. Never put this key in an app or in git.

If `supabase/functions/.env` is older than Phase 3, `pnpm db:start` adds `MAPS_PROVIDER=fake` to it. After changing either setting yourself, run `pnpm db:stop && pnpm db:start`.

`pnpm db:reset` also loads a sample service area around greater Cairo and sample prices from `supabase/seed`. To add them to a database you want to keep, run that SQL file in Studio. They are invented, and must never be loaded in production.

## Run

```sh
adb reverse tcp:54321 tcp:54321     # lets the phone reach the local stack over USB
cd apps/rider && flutter run --dart-define-from-file=../../.env.dev.json   # or apps/driver
pnpm --filter @4b/admin dev         # or @4b/share; http://localhost:3000
```

**Sign in to an app:** no message is sent yet, so use a test number: `010000` followed by any 5 digits, with the code `123456`. Test numbers work only where `OTP_TEST_PREFIX` and `OTP_TEST_CODE` are set. Repeat `adb reverse` after reconnecting the phone.

**Sign in to the admin site:** run `pnpm staff:add you@example.test super_admin`, which prints a password, then scan the QR code with an authenticator app.

**Check a price:** sign in to the rider app, then allow location or choose **Enter pickup myself**. Choose a pickup and a destination by search or on the map, and the app shows the prices. The request button arrives in Phase 5. **Saved places** is in the Account tab.

**Play a trip:** `pnpm trip:simulate` signs in a made-up rider and two drivers, plays two trips through the real API and prints each step. Nothing shows in the apps yet.

**Create test drivers:** in the admin site, open **Drivers**, then **New test driver**. It makes a driver with a test number, and approves everything unless you untick that. You can add your own photos; the rest are placeholders. The page shows the number and code to sign in to the driver app. Each number gets one code a minute, in both apps together, so wait a minute first. It needs `TEST_PHONE_PREFIX` and `TEST_SIGN_IN_CODE`, which `pnpm db:start` writes to `apps/admin/.env.local`.

**Approve a driver by hand:** sign in to the driver app with a test number and follow the three steps. Any photo will do. Then open **Drivers** in the admin site as `super_admin` or `operations`, approve the vehicle and each document, and approve the driver. Bring the driver app back to the front to see the result. An approval can be withdrawn on the same page. The search box finds a driver by either name, in every list. `pnpm db:api-test` and `pnpm admin:test` leave sample drivers in the local lists.

Docker Desktop must be open for all of this. After closing Docker or restarting the computer, run `pnpm db:stop && pnpm db:start`, because `db:start` alone can leave the Edge Functions stopped. Your local data is kept.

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
