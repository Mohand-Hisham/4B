# 4B

A ride-hailing platform for Cairo: Flutter rider and driver apps, a Next.js admin dashboard and trip-sharing page, and a Supabase backend. It is a portfolio project built to production standards, and it must not carry real passengers yet.

Only the foundation exists so far. See the [roadmap](docs/ROADMAP.md) for progress and the [architecture](docs/ARCHITECTURE.md) for the design.

## Requirements

- Flutter 3.50.3 with the Android SDK and an emulator
- Node.js 22 and pnpm 10.29.3
- Docker Desktop

## Set up

```sh
pnpm install --frozen-lockfile
flutter pub get --enforce-lockfile
pnpm db:start
```

The first `pnpm db:start` downloads several container images.

## Run

```sh
cd apps/rider && flutter run        # or apps/driver; uses the dev flavor
pnpm --filter @4b/admin dev         # or @4b/share; http://localhost:3000
```

Supabase Studio runs at http://127.0.0.1:54323 while the local stack is up.

## Check

```sh
flutter analyze
dart run tool/check_repo.dart       # import rules and exact versions
cd apps/rider && flutter test       # run in each app and package; core and domain use dart test
cd apps/rider && flutter test integration_test --flavor dev   # needs an emulator

pnpm db:reset && pnpm db:test && pnpm db:advisors && pnpm db:api-test
pnpm web:check && pnpm web:test && pnpm web:build && pnpm web:smoke

sh tool/scan.sh secrets             # needs Docker; use Git Bash on Windows
sh tool/scan.sh dependencies
```

[CI](.github/workflows/ci.yml) runs all of these on every pull request.
