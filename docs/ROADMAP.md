# 4B: Roadmap

Status: approved on 2026-12-26. Requirement IDs are in [PRD.md](PRD.md) and test IDs in [TEST_PLAN.md](TEST_PLAN.md).

## How phases work

- One phase at a time, each on its own branch, such as `phase-0-foundation`.
- A phase ends with a report: real test output, what is mocked, what is missing and any risks.
- The next phase starts only after you approve the report.
- T-UI-1 (RTL, large text, screen reader) runs for the screens added in every phase, starting with Phase 0.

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

**Status:** built on `phase-0-foundation`. You asked for Phase 1 on 2026-12-26, before this branch was merged. Branch protection on `main` is on: it requires `All checks` on an up-to-date branch, for administrators too. CI has not run yet, because GitHub stops every job while the account has a billing issue (seen on 2026-12-26). Both phases need a passing run before they are merged.

## Phase 1: Identity

**Build:** phone sign-in with test numbers, the message provider interface, rider and driver profiles, staff roles with MFA, consent.

**Accept when** T-AUTH-1 to T-AUTH-3 and T-RLS-1 to T-RLS-4 pass for the tables that exist.

**Mocked:** WhatsApp and SMS delivery.

**Status:** built on `phase-1-identity`, on top of `phase-0-foundation`, awaiting approval.

**Left for later:** inviting staff from the admin site and the screens for suspending people (Phase 8), CAPTCHA and real message providers (Phase 11), the real terms and privacy policy (Phase 11), a support contact on the suspended screen, and going back to the code screen after Android closes the app.

## Phase 2: Driver onboarding

**Build:** driver and vehicle details, document upload, admin review, expiry handling.

**Accept when** T-DOC-1 and T-DOC-2 pass, and a test driver goes from sign-up to approval through both apps.

## Phase 3: Maps and fares

**Needs from you:** a Google Cloud project with billing, restricted keys and a budget alert.

**Build:** maps, place search, service area, versioned pricing, quotes.

**Accept when** T-FARE-1 and T-FARE-2 pass, manual location entry works with GPS denied, and no server key is found in the built apps.

## Phase 4: Trip engine

**Build:** state machine, matching, offers, idempotency and cancellation. Mostly server work, with the simulator.

**Accept when** T-STATE-1 and T-STATE-2, T-CONC-1 and T-CONC-2, T-IDEM-1 and T-IDEM-3, and T-MATCH-1 to T-MATCH-4 pass.

## Phase 5: Live trip

**Build:** request, tracking, driver trip screens, foreground location, recovery, history, destination change.

**Accept when**
- T-REC-1, T-LOC-1, T-LOC-2, T-RLS-5 and T-FARE-3 pass, and T-E2E-1 passes up to trip completion.
- A trip completes on two real Android phones with the driver app in the background.

## Phase 6: Money

**Build:** cash provider, ledger, commission, debt limit, settlements, promos, earnings.

**Accept when** T-LEDG-1 to T-LEDG-3, T-IDEM-2 and T-CONC-3 pass, and T-E2E-1 includes payment.

## Phase 7: Safety and communication

**Needs from you:** a Firebase project.

**Build:** chat, SOS, trusted contacts, trip sharing, ratings, push notifications.

**Accept when** T-SAFE-1, T-SAFE-2, T-CHAT-1 and T-RATE-1 pass, the full T-E2E-1 passes, and push arrives on a real phone.

## Phase 8: Admin operations

**Build:** live trips, users, pricing and promos, disputes, SOS queue, audit log.

**Accept when** T-ADM-1 and the full T-RLS-3 pass.

## Phase 9: Hardening and staging

**Needs from you:** a new Supabase staging project (possibly paid) and a Sentry project.

**Build:** staging deployment, monitoring, retention, account deletion, load test.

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
- [ ] Real prices approved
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
