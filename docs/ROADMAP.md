# 4B: Roadmap

Status: approved on 2026-12-26. Phase 1.5 and the design rules were added later that day, at your request. Requirement IDs are in [PRD.md](PRD.md) and test IDs in [TEST_PLAN.md](TEST_PLAN.md).

## How phases work

- One phase at a time, each on its own branch, such as `phase-0-foundation`.
- A phase ends with a report: real test output, what is mocked, what is missing and any risks.
- The next phase starts only after you approve the report.
- T-UI-1 (RTL, large text, screen reader) runs for the screens added in every phase, starting with Phase 0.
- From Phase 1.5 on, every rider and driver screen follows [DESIGN.md](DESIGN.md), which lists the screens for each phase. Each phase starts by settling its open questions and missing frames there. It ends with T-DES-1 for those screens.

## Phase 0: Foundation

**Needs from you:** Docker Desktop, Android SDK and your go-ahead to start.

**Decided:** the GitHub repository is public, so GitHub's free plan can block failing merges. Phase 0 turns on branch protection for `main`. CLAUDE.md also requires all CI checks to pass before any merge.

**Build:** monorepo, two empty Flutter apps, admin and share shells, design system, localization, local Supabase with the three schemas, CI.

**Accept when**
- Both apps build and open in Arabic and English on an Android emulator.
- Admin and share build.
- The local database rebuilds from zero, with default privileges revoked.
- A pull request with a deliberately failing test is blocked from merging by GitHub, then closed.
- Secret and dependency scans run. Exact package versions are pinned.

**Status:** built on `phase-0-foundation`. You asked for Phase 1 on 2026-12-26, before this branch was merged. Branch protection on `main` is on: it requires `All checks` on an up-to-date branch, for administrators too. GitHub stopped every CI job because of a billing issue on the account until 2026-12-28. Merged in pull request #1 on 2026-12-28, with every CI check passing.

## Phase 1: Identity

**Build:** phone sign-in with test numbers, the message provider interface, rider and driver profiles, staff roles with MFA, consent.

**Accept when** T-AUTH-1 to T-AUTH-3 and T-RLS-1 to T-RLS-4 pass for the tables that exist.

**Mocked:** WhatsApp and SMS delivery.

**Status:** built on `phase-1-identity`, on top of `phase-0-foundation`, approved on 2026-12-26. Merged in pull request #2 on 2026-12-28, with every CI check passing.

**Left for later:** inviting staff from the admin site and the screens for suspending people (Phase 8), CAPTCHA and real message providers (Phase 11), the real terms and privacy policy (Phase 11), a real support contact (Phase 11), and going back to the code screen after Android closes the app.

## Phase 1.5: Apply the design

Phases 0 and 1 were built before the design existed. This phase brings their mobile screens in line with [DESIGN.md](DESIGN.md), on `phase-1-5-design`, on top of `phase-1-identity`. The sign-in rules, database and admin site don't change.

**Decided:** "Contact support" shows a placeholder address, `support@example.com`, in dev and staging builds. Public builds hide the button until there is a real one. Shadows are matched by eye.

**Build**
1. Phase 0: replace the theme in `packages/design_system` with the light and dark colour roles, bundled Readex Pro, type, spacing and radius, and add the components these screens need.
2. Phase 1: rebuild phone entry, code entry with six boxes, registration, terms, privacy, loading, error and suspended screens, for both apps.
3. New: the welcome screen with a language choice, then Account and Settings with language, dark mode, the documents and sign out.
4. Restyle the placeholder home screens. The rider's real home arrives in Phase 3 and the driver's in Phase 5.

**Accept when**
- T-DES-1 and T-UI-1 pass for every screen above, in Arabic and English, light and dark.
- The existing tests still pass, including T-AUTH-1 to T-AUTH-3. Tests that check wording or layout change only where the design changes it, and the report lists each one.
- You have compared both apps with the frames on a real phone.

**Status:** built on `phase-1-5-design`, approved on 2026-12-26. Merged in pull request #3 on 2026-12-28, with every CI check passing. The device tests passed for both apps on a real Android 15 phone on 2026-12-26. You compared the screens with the frames the same day and confirmed that they match. The support contact was added after that and hasn't been on the phone.

## Phase 2: Driver onboarding

**Decided on 2026-12-26:** the criminal record certificate shows an issue date and is accepted for 3 months. The national ID and both licences need a photo of each side.

**Build:** driver and vehicle details, document upload, admin review of drivers and vehicle changes, changing a rejection from the admin site, expiry handling.

**Accept when** T-DOC-1 and T-DOC-2 pass, and a test driver goes from sign-up to approval through both apps.

**Status:** built on `phase-2-driver-onboarding`, on top of `phase-1-5-design`, approved on 2026-12-27. Merged in pull request #4 on 2026-12-28, with every CI check passing. The device tests passed for both apps on a real Android 15 phone on 2026-12-26: a new driver signs up, fills in everything and sends the application, with generated photos. Still open: the real camera, seeing the approval on the phone, and T-DES-1.

**Added on your request:** the admin site can create test drivers, approved or waiting for review, where test numbers are on.

**Mocked:** nothing on the server. The device test and the widget tests supply photos instead of the camera.

**Left for later**
- Phase 5: going online, which must ask `private.driver_blockers`, and forcing a driver offline when a document expires.
- Phase 7: push reminders 30, 7 and 1 days before a document expires, and a message when a review is finished. Until then the driver opens the app to see it.
- Phase 9: deleting replaced documents, and photos that were uploaded but never saved.

## Phase 3: Maps and fares

**Needs from you:** a free Geoapify key, for real places and routes. Without one, the local stack uses made-up places.

**Decided on 2026-12-27:** no Google Maps, so no billing account is needed. The map is MapLibre with OpenFreeMap tiles. Search, addresses and routes come from Geoapify, called only from the server. Ride options show only the seats for now, and screens without a frame are built from existing parts.

**Build:** maps in the 4B colours, location permission, rider home, place search, saved places, service area, versioned pricing, quotes and the ride options.

**Accept when** T-FARE-1, T-FARE-2 and T-RLS-1 for saved places pass, manual location entry works with GPS denied, and no server key is found in the built apps.

**Status:** built on `phase-3-maps-and-fares`, on top of `phase-2-driver-onboarding`, approved on 2026-12-28. Merged in pull request #5 on 2026-12-28, with every CI check passing.

**Results on 2026-12-27**, on this computer and one Android phone:

| Check | Result |
|---|---|
| Database tests, on a database built from zero | 1,049 passed |
| Edge Function tests | 42 passed |
| API tests | 45 passed |
| App and package tests | 279 passed |
| Admin site in a browser | 35 passed |
| Rider test on a phone, with the real map, search and prices, and no location | passed |
| No server key in the rider and driver apps (T-MAP-1) | passed, in debug builds |
| Secret and dependency scans | nothing found |

**T-DES-1:** the location, plan, confirm, home and saved places screens were compared with their frames on the phone, some in dark and some in Arabic. **Not checked on a phone:** the location prompt and the rider's own position, the outside-area screen, and moving the map by hand.

**Mocked:** the prices and the service area are samples. New checkouts, CI and the API tests use made-up places and routes. Widget tests replace the map. The phone test loads the real map, and uses the map service that the local stack is set to.

**Left for later**
- Phase 5: the request button (Phase 4 built the server side of it), minutes to pickup, recent places, and prices for a changed destination.
- Phase 8: a map in the admin site, and changing prices and the service area there. Until then they are changed with SQL.
- Phase 9: deleting old quotes.

## Phase 4: Trip engine

**Build:** state machine, matching, offers, idempotency and cancellation. Mostly server work, with the simulator.

**Accept when** T-STATE-1 and T-STATE-2, T-CONC-1 and T-CONC-2, T-IDEM-1 and T-IDEM-3, and T-MATCH-1 to T-MATCH-4 pass.

**Status:** built on `phase-4-trip-engine`, on top of `phase-3-maps-and-fares`, approved on 2026-12-28. Merged in pull request #6.

**Results on 2026-12-28**, on this computer:

| Check | Result |
|---|---|
| Database tests, on a database built from zero | 1,959 passed, 910 of them new |
| API and race tests | 60 passed, 15 of them new |
| T-CONC-1: 50 drivers, 100 times | one winner each time |
| Everybody acting at once for 12 seconds | no deadlock, no wrong step |
| Race tests with a row lock taken out on purpose | fail, as they should |
| Security advisor | no warning |

The apps didn't change, so nothing was run on a phone.

**Mocked:** driver positions and test approvals are written with SQL in the simulator and the API tests, because going online arrives in Phase 5. The simulator uses a made-up route.

**Left for later**
- Phase 5: every screen, going online and reporting positions, live updates, `trip_locations`, the driver's photo and position for the rider, what a rider sees after a search ends, and a job that puts unseen drivers offline.
- Phase 6: the debt limit and unconfirmed cash as reasons not to offer a trip, payments, the ledger and promo codes.
- Phase 7: push messages for offers and changes.
- Phase 8: the admin pages. `admin_cancel_trip` and `admin_complete_trip` exist on the server already.
- Phase 9: deleting old trips, offers and idempotency keys, and an alert when the matching job stops or logs `matching_failed`.

**Decided on 2026-12-28, after the first report**
- The waiting fee is limited to 10 paid minutes. The length was picked during the build and is a setting.
- If the driver who won a trip cancels, the drivers who lost it are asked again. Those who rejected it or didn't answer aren't.
- An offer doesn't show the pickup address or point, although D19 does. The driver sees them after accepting.
- A trip stores both addresses, and Cairo has districts, so an offer says "Downtown" and not "Greater Cairo". The 19 districts are samples with approximate centres.

## Phase 5: Live trip

**Build:** request, changed prices, searching, tracking, arrival and fare, cancellation, going online, driver trip screens, trip offer sound, foreground location, recovery, offline trip view, trip history and details, destination change.

**Accept when**
- T-REC-1, T-LOC-1, T-LOC-2, T-RLS-5 and T-FARE-3 pass, and T-E2E-1 passes up to trip completion.
- A trip completes on two real Android phones with the driver app in the background.

## Phase 6: Money

**Build:** cash provider, ledger, commission, debt limit, settlements, promos and the promo code screen, earnings.

**Accept when** T-LEDG-1 to T-LEDG-3, T-IDEM-2 and T-CONC-3 pass, and T-E2E-1 includes payment.

## Phase 7: Safety and communication

**Needs from you:** a Firebase project.

**Build:** chat, SOS, trusted contacts, trip sharing, ratings, push notifications and the setting for trip updates.

**Accept when** T-SAFE-1, T-SAFE-2, T-CHAT-1 and T-RATE-1 pass, the full T-E2E-1 passes, and push arrives on a real phone.

## Phase 8: Admin operations

**Build:** live trips, users, pricing and promos, disputes, "Report a problem" in both apps, SOS queue, audit log.

**Accept when** T-ADM-1 and the full T-RLS-3 pass.

## Phase 9: Hardening and staging

**Needs from you:** a new Supabase staging project (possibly paid) and a Sentry project.

**Build:** staging deployment, monitoring, retention, account deletion with its app screen, load test.

**Accept when** T-RET-1, T-DEL-1, T-LOAD-1, T-OPS-1 and T-SEC-1 pass, with no high or critical finding open and every alert tested.

## Phase 10: iOS

**Needs from you:** Apple Developer and Codemagic accounts and an iPhone.

**Accept when** Codemagic produces signed builds, and a full trip works on a real iPhone with the driver app in the background.

## Phase 11: Production gate

No real passengers until every item is complete:

- [ ] Legal review: ride-hailing licence, motorbikes, insurance, tax, data protection, retention
- [ ] Privacy policy, terms and driver agreement in Arabic and English
- [ ] Production project with paid backups and Point-in-Time Recovery
- [ ] WhatsApp and SMS accounts, delivery tested on Egyptian networks, spending cap set
- [ ] Real support contact in place of the placeholder
- [ ] Test numbers off: `OTP_TEST_*` on the server and `TEST_*` on the admin site are not set
- [ ] Real prices, the real service area and its districts approved and loaded, without the samples in `supabase/seed`
- [ ] Map service: `MAPS_PROVIDER` not set, a production `GEOAPIFY_KEY`, a plan with enough credits, and an alert on usage. The free plan has 3,000 credits a day and 5 requests a second
- [ ] Map tiles: decide whether OpenFreeMap, which has no guarantee, is good enough or 4B needs its own or paid tiles
- [ ] SOS staffed, emergency numbers verified, response rehearsed
- [ ] Independent security test
- [ ] On-call contact and incident plan
- [ ] Small invited pilot completed

## Store checklist

**Google Play**
- [ ] Current target API level confirmed
- [ ] Foreground service declaration for `location`, with a video of the driver flow
- [ ] Precise location declaration. Google lists it as available from December 2026, with a policy deadline of 27 January 2027
- [ ] Check the Android 17 location button rule for the rider app's one-time location request
- [ ] Confirm that background location permission isn't needed; if it is, complete that declaration
- [ ] Data safety form matches SECURITY.md
- [ ] Account deletion in the app and on the web
- [ ] Test accounts and instructions for reviewers, content rating, Arabic and English listings

**App Store**
- [ ] Location purpose text in both languages
- [ ] Background location justified for the driver app
- [ ] Privacy details and privacy manifests
- [ ] Account deletion, demo accounts and review notes

Sources: [Play permissions policy](https://support.google.com/googleplay/android-developer/answer/16558241), [Play foreground location rules](https://support.google.com/googleplay/android-developer/answer/17033915?hl=en), [Play deadlines](https://support.google.com/googleplay/android-developer/table/12921780), [GitHub protected branches](https://docs.github.com/en/repositories/configuring-branches-and-merges-in-your-repository/managing-protected-branches/about-protected-branches). App Store items still need checking against Apple's current rules in Phase 10.
