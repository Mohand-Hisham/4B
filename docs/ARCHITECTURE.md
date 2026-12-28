# 4B: Architecture

Status: approved on 2026-12-26. Requirement IDs refer to [PRD.md](PRD.md). Tables are defined in [DATABASE.md](DATABASE.md).

## 1. Overview

```mermaid
flowchart LR
  R[Rider app] --> API
  D[Driver app] --> API
  A[Admin, Next.js] --> API
  S[Share page] --> EF
  subgraph Supabase
    API[Data API: api schema] --> PG[(Postgres + PostGIS)]
    AU[Auth] --> PG
    RT[Realtime] --- PG
    ST[Private Storage]
    EF[Edge Functions] --> PG
    CR[Cron] --> PG
  end
  R <--> RT
  D <--> RT
  A <--> RT
  EF --> GM[Google Maps]
  EF --> FCM[FCM]
  EF --> OTP[WhatsApp / SMS]
```

**Core principle:** Postgres is the only authority for trips and money. Apps ask for changes and never write them directly. Realtime and push messages only tell an app to refresh; losing one never changes the truth.

## 2. Stack

| Part | Choice | Reason |
|---|---|---|
| Mobile | Flutter, Riverpod, go_router | As you specified |
| Monorepo | Dart pub workspaces | Built into Dart. Add Melos only if scripting needs it |
| Backend | Supabase | Transactions and row locks suit matching and ledgers |
| Admin, share page | Next.js + TypeScript | Server-side access control and strong tables |
| Decimals in Dart | `decimal`, wrapped by `Money` in `packages/domain` | Money never passes through `double` |
| Errors | Sentry | Mobile, web and Edge Functions |

Version notes, checked on 26 December 2026:

- `supabase_flutter` v3 has only development releases (`3.0.0-dev.22`), so 4B pins the stable 2.18.6. Phase 1 checked again and builds on it.
- Supabase CLI v3 targets the local stack by default, and hosted changes need `--remote`, plus `--yes` in CI.
- Flutter 3.50 moved Material into the `material_ui` package. Import that, not `package:flutter/material.dart`.
- Supabase CLI 3.8.0 ignores `auth.sms.otp_length` and `auth.sms.otp_expiry` on the local stack. Nothing relies on them there.
- TypeScript stays on 6.0 and ESLint on 9 until Next.js's lint rules support newer versions.

## 3. Repository

```
apps/rider        apps/driver       Flutter apps
apps/admin        apps/share        Next.js apps, deployed separately
packages/core          errors, results, logging, config (pure Dart)
packages/domain        entities, money, trip states, interfaces (pure Dart)
packages/data          Supabase implementations of domain interfaces
packages/account       sign-in, registration, account, settings and shared routes for both apps
packages/design_system theme, widgets
packages/l10n          Arabic and English strings for the apps and the web, language setting
packages/web_common    language, page shell and security headers for both web apps
packages/maps          map widgets, location service
packages/testing       fakes, builders, trip simulator
supabase/migrations    supabase/functions    supabase/tests    supabase/seed
tool                   repository checks and scans
tests                  checks against the running web apps and Data API
```

Dart package names start with `fourb_`, because a name can't start with a digit. `maps` and `supabase/seed` are created in the phase that first needs them. `core` holds only configuration so far. `account` exists because sign-in is the same in both apps; it follows the same layers as a feature.

**Design:** [DESIGN.md](DESIGN.md) is the source for the mobile look. `packages/design_system` is the only place its values and shared components are written in code; features use them through the theme and shared widgets.

Each feature has `presentation`, `application` and `domain` folders. Dependencies point inwards: `domain` imports neither Flutter nor Supabase, and only `packages/data` imports Supabase. CI checks the import rules with `tool/check_repo.dart`.

## 4. Trip state machine

```mermaid
stateDiagram-v2
  [*] --> searching
  searching --> accepted: driver accepts
  searching --> no_drivers_found: 180 s
  searching --> cancelled: rider or admin
  accepted --> arrived: driver
  accepted --> searching: driver cancels
  accepted --> cancelled: rider or admin
  arrived --> in_progress: driver
  arrived --> searching: driver cancels
  arrived --> cancelled: rider, admin, or driver for no-show
  in_progress --> completed: driver or admin
  in_progress --> cancelled: admin, with reason
  completed --> [*]
  cancelled --> [*]
  no_drivers_found --> [*]
```

Two additions to the approved plan, both to stop trips getting stuck:

- **No-show:** a driver who has waited 10 minutes can end the trip. Otherwise the trip would be sent to another driver for a rider who isn't there.
- **Admin completion:** staff can complete a trip, with a reason, if the driver's phone is lost.

After 3 driver cancellations, a trip ends as `no_drivers_found` instead of searching again.

**Every transition function:**

1. Reads the caller from the JWT and checks their role in this trip.
2. Returns the saved result if the idempotency key was already used.
3. Locks the trip row, then validates the transition.
4. Updates the trip, then writes a `trip_events` row and any notifications in the same transaction.

Lock order is always trip, then driver, then balance, which prevents deadlocks between functions.

**Location checks:** marking arrived more than 300 m from pickup, or completing more than 500 m from the destination, is allowed with a reason and flagged for review. Poor GPS must not trap a driver.

## 5. Matching

1. The rider submits a quote ID. The server checks the quote, active trips, blocks and rate limits, creates the trip and sends the first batch, all in one transaction.
2. Eligible drivers are approved, online, seen in the last 60 seconds, within the radius, using the right vehicle type, below the debt limit, free of other trips and live offers, and not already tried for this trip.
3. Drivers are ranked by straight-line distance using a PostGIS index. This avoids a paid routing call per driver.
4. A cron job runs every 5 seconds, expires old offers and sends the next batch. If everyone rejects, the next batch goes out immediately.

**Accepting** locks the trip and checks that it is `searching` and the offer is `pending` and unexpired. It then locks the driver, rechecks eligibility, assigns them and marks the other offers `superseded`. Unique indexes on active trips are the second safeguard. Losing drivers get `trip_taken`, which is an ordinary result, not an error.

Because expiry is checked at acceptance, a slow cron job can delay the next batch but can never allow a late accept.

## 6. Fares

The `quote-fare` Edge Function checks the service area, calls Google Routes, and stores one quote per vehicle type.

```
fare       = max(minimum, base + km × per_km + min × per_min), rounded to whole EGP
gross      = fare + waiting_fee
discount   = promo discount, rounded down to whole EGP, never above fare
rider pays = gross − discount
commission = round(gross × commission_rate, 2)
driver net = gross − commission
```

`round` is Postgres `numeric` rounding (half away from zero). Waiting fees start after the free period and are fixed when the trip starts.

**Changing destination:** the server prices the route from pickup, through the car's current position, to the new destination. The new fare applies only when the rider accepts it.

## 7. Payments and driver balance

```
PaymentProvider
  authorize(trip)   cash: nothing to do
  capture(trip)     cash: wait for the driver's confirmation
  refund(payment)   cash: record a manual adjustment
```

The ledger is append-only. A positive balance means 4B owes the driver.

| Example: fare 100, promo 20, commission 10 | Amount |
|---|---|
| Cash the driver collects | 80.00 |
| Ledger: `commission` | −10.00 |
| Ledger: `promo_credit` | +20.00 |
| Change in balance | +10.00 |
| Driver keeps | 90.00 |

Entries are written when the trip completes, not when cash is confirmed, so a driver can't avoid commission by never confirming. Unconfirmed cash blocks the next trip. If a rider didn't pay, staff can reverse entries through a dispute.

## 8. Realtime and location

| Topic | Readers | Content |
|---|---|---|
| `user:{user_id}` | That user | Offers, trip state changes, chat notices |
| `trip:{trip_id}:{assignment_no}` | Rider and the assigned driver | Driver position |
| `ops` | Operations and super admin | Live trips, SOS |

- All channels are private, with access policies on `realtime.messages`. Public access is turned off. Only the server sends.
- Realtime checks access when a client joins. The assignment number therefore gives each new driver a new topic, so a driver who cancelled can't keep listening on the old one. The server stops sending when the trip ends.
- The driver app sends its position every 4 seconds on a trip and every 15 seconds when idle online. The server drops positions that are old, inaccurate or physically implausible.
- `driver_presence` holds only the latest position. `trip_locations` is written only during active trips.

**Android:** going online starts a visible foreground service of type `location` while the app is open. According to Android's documentation, a location service started this way doesn't need the background location permission. The service stops when the driver goes offline.

## 9. Failure and recovery

| Failure | Response |
|---|---|
| Reply lost | Retry with the same idempotency key, with increasing delays |
| Realtime disconnected | Show a banner, poll every 10 seconds, reload on reconnect |
| App restarted | Call `get_active_trip` before showing the home screen |
| Transition made offline | Store one pending action with its key; the server decides when it arrives |
| Driver unseen for 5 min with no trip | Set offline |
| Driver unseen for 3 min on a trip | Alert operations; never cancel automatically |
| Google Routes unavailable | Show a retry; never guess a fare |
| Push fails | The outbox retries; in-app state is unaffected |

Trip and transition data is cached locally only to display the last known state. The server's answer always replaces it.

## 10. Server interface

Clients can reach only the `api` schema.

| Functions in `api` | Caller |
|---|---|
| `request_trip`, `cancel_trip`, `accept_destination_change`, `apply_promo`, `save_place`, `delete_place` | Rider |
| `set_online`, `report_location`, `accept_offer`, `reject_offer`, `mark_arrived`, `start_trip`, `complete_trip`, `driver_cancel_trip`, `confirm_cash` | Driver |
| `get_driver_setup`, `save_driver_details`, `save_vehicle`, `start_document_upload`, `save_document`, `submit_onboarding` | Driver, for their own application |
| `get_active_trip`, `send_message`, `rate_trip`, `trigger_sos`, `create_share`, `save_trusted_contact`, `delete_trusted_contact`, `set_trip_updates`, `report_problem`, `request_account_deletion` | Rider or driver |
| `redeem_login_code` | Anyone, before sign-in |
| `get_account`, `save_account` | Any signed-in phone account |
| `issue_login_code`, `discard_login_code` | Only the `send-otp` function |
| `admin_list_drivers`, `admin_get_driver`, `admin_open_document`, `admin_review_vehicle`, `admin_review_document`, `admin_review_driver` | Operations and super admin, with MFA |
| Other `admin_*` | Staff, by role, with MFA |

| Edge Function | Purpose |
|---|---|
| `quote-fare`, `places-search` | Google calls with a server-only key |
| `send-otp` | Auth hook: issues the code and sends it by WhatsApp, then SMS |
| `push-dispatch` | Sends the notification outbox to FCM |
| `share-view` | Returns limited trip data for a valid share token |
| `document-url` | Creates signed upload and view links, and logs staff views |
| `account-deletion` | Handles the public deletion page and the deletion job |

Errors have a stable code, such as `invalid_transition`, `quote_expired`, `trip_taken`, `debt_limit_reached` or `rate_limited`. Apps translate codes into Arabic or English.

**Driver documents:** the app asks `document-url` for an upload link. The function calls `start_document_upload` as the driver, so the database checks the caller, counts the request and picks the path. The app sends the photo to that link, then calls `save_document`, which checks that the file belongs to the driver and hasn't been used before. When staff open a photo, the admin server gets a view link in the same way, through `admin_open_document`, which writes the audit log first. It passes the photo on, so the browser never sees the link.

**Sign-in:** the app asks Supabase Auth for a code. Auth calls `send-otp`, which stores a six-digit code in `login_codes` and delivers it. The app gives the typed code to `redeem_login_code`, receives a one-time token, and passes that to Auth, which starts the session. [SECURITY.md](SECURITY.md#3-sign-in-and-sessions) explains why there are two steps.

## 11. Environments and deployment

| | Dev | Staging | Production |
|---|---|---|---|
| Supabase | Local Docker | New hosted project | Scripted; created before launch |
| Sign-in codes | Fixed test numbers | Fixed test numbers | WhatsApp and SMS |
| Google Maps | Real key, low quota | Separate key | Separate key |
| App ID suffix | `.dev` | `.staging` | None |

Each environment is an Android flavor: `dev`, `staging` or `prod`. App IDs are `com.fourb.rider` and `com.fourb.driver`. They can't change after the first Play Store upload, so confirm them before then. Release builds are unsigned until signing is set up for staging.

**Release order:** migrations, then Edge Functions, then web, then mobile. Staging deploys on merge to `main`. Production requires a manual approval.

**Rollback:** migrations are additive first: add, move the code over, then remove in a later release. The previous app version therefore keeps working. Faulty migrations are corrected with a new migration, not by editing history. Web and functions redeploy the previous version. Mobile uses staged rollout and a minimum-version setting.

**Backups:** Supabase's daily backups need a paid plan, so staging on the free plan uses scheduled `db dump` exports. Database backups don't include Storage files, which need their own copy. Production targets are at most 1 hour of lost data (using Point-in-Time Recovery) and 4 hours to restore. Phase 9 rehearses a restore.

## 12. Monitoring

Alerts cover SOS unacknowledged for 60 seconds, a stalled matching job, a balance that doesn't equal its ledger, a rise in `no_drivers_found`, code delivery failures, Maps spending, app crashes and database load. Logs carry a request ID and trip ID, and never codes, tokens, phone numbers, chat text or exact coordinates.

## 13. Sources

- [Realtime Authorization](https://supabase.com/docs/guides/realtime/authorization), [Send SMS hook](https://supabase.com/docs/guides/auth/auth-hooks/send-sms-hook), [Cron](https://supabase.com/docs/guides/cron), [Backups](https://supabase.com/docs/guides/platform/backups)
- [supabase-flutter v3](https://supabase.com/changelog/supabase-flutter-v3), [CLI v3](https://supabase.com/changelog/supabase-cli-v3)
- [Android foreground service types](https://developer.android.com/develop/background-work/services/fgs/service-types), [while-in-use location](https://developer.android.com/codelabs/while-in-use-location)
