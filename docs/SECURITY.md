# 4B: Security and Privacy

Status: approved on 2026-12-26. These are planned controls. Nothing here is legal advice.

**In place after Phase 0:** closed default privileges, one exposed schema, secret and dependency scans, exact versions, web security headers, and cleartext traffic and backups turned off in the Android apps. Everything else is still planned.

## 1. What we protect

Live and past locations, identity documents, phone numbers, chat, driver balances, staff access, and the integrity of trips and fares.

## 2. Main threats

| Threat | Planned control |
|---|---|
| A user reads another user's trip or documents | RLS, private buckets, isolation tests for every table |
| A modified app sends its own fare or status | The server accepts only a quote ID and named actions |
| Two drivers take one trip | Row lock plus unique indexes |
| Retries create duplicate trips or charges | Idempotency keys plus unique ledger entries |
| Code requests used to run up SMS costs | Limits by phone, IP and total; CAPTCHA; Egyptian numbers only; spending cap |
| A driver fakes their GPS | Plausibility checks, flags and staff review. This can be reduced, not eliminated |
| Stalking through location | Access only during an active trip; new topic for each driver; expiring share links |
| A staff account is stolen or misused | MFA, limited roles, audit log, logged document views |
| Driver account sharing | Rider sees photo and plate; reports go to support. Remaining risk without selfie checks |
| Promo abuse | Limits per rider and in total, counted under a lock |
| Leaked keys | Secret scanning, restricted keys, rotation steps |
| Harassment in chat | Trip-only chat, reporting, staff access only for disputes |

## 3. Sign-in and sessions

- Codes have 6 digits, expire in 5 minutes, and allow 5 attempts.
- Access tokens last 1 hour at most. Refresh tokens are kept in Android Keystore-backed or iOS Keychain storage.
- Roles are read from `staff`, `drivers` and `riders` tables. User-editable metadata is never used for access decisions.
- Suspending or deleting a user revokes their sessions. Sensitive functions also check the current account status, because an existing token can remain valid until it expires.
- Staff sign in with email, password and an authenticator app. Accounts are by invitation only.

## 4. Limits

| Action | Limit |
|---|---|
| Request a code | 1 per 60 s and 5 per hour for each phone, plus IP and project limits |
| Fare quote | 20 per 10 min per user |
| Place search | 60 per 10 min per user |
| Trip request | 5 per 10 min per user |
| Chat | 20 per min per user |
| Position report | 1 per 2 s per driver |
| Share page | 60 per min per IP |

Supabase's own default is 30 SMS messages per hour for the whole project, so it must be raised deliberately before launch. SOS is never blocked by a limit; repeated presses update the same incident.

## 5. Secrets and keys

- Apps contain only the Supabase publishable key and restricted Maps keys. Anything in an app can be extracted, so none of it is treated as secret.
- The Android Maps key is limited to our package name, signing certificate and the Maps SDK. The server key is limited to Routes and Places and is stored only in Edge Function secrets.
- Supabase secret keys, FCM credentials, provider keys and signing files are stored in the relevant secret store, never in git.
- CI uses separate, limited credentials for staging and production, and scans every change for secrets.
- A leaked key is revoked first and investigated second.

## 6. Privacy and retention

**Collected:** phone, name, photo, trip details, location during use, chat, ratings, device push token. Drivers also provide identity, licence, vehicle and criminal record documents.

**Location rules**

- Rider app: only while the app is in use.
- Driver app: while online, with a permanent notification. Used by the server for matching.
- Riders see a driver's position only during their own active trip. Drivers see the pickup point, never the rider's live position.
- Trails are recorded only during trips. Retention periods are in [DATABASE.md](DATABASE.md#8-retention).

**Conflict to resolve before launch**

You chose to delete trails after 30 days. News coverage of Law 87 of 2018 reports that licensed ride-hailing companies must keep user data for 180 days and provide it to security authorities on request. I haven't found the law's executive regulations, so I can't say whether trails are included. Egypt's data protection law (151 of 2020) also has executive regulations, issued in late 2025, with a one-year period to comply.

- Demo: 30 days, with test users only.
- Launch: a lawyer decides. If longer storage is required, older trails move to a restricted archive that support and operations staff can't open, and the privacy policy says so.
- The lawyer should also cover sensitive data (criminal records), hosting data outside Egypt, and required licences.

**Account deletion**

1. Available in the app and on a public web page, as Google Play requires.
2. Not possible during an active trip.
3. Signs the user out everywhere, then removes personal details, documents, contacts, devices and photos within 30 days.
4. Trip and money records that must be kept lose the user's identity where the law allows. Outstanding debt doesn't block deletion.
5. The privacy policy lists what is kept and why.

## 7. Public trip sharing

The link contains a random 256-bit token, and only its hash is stored. The page shows the driver's first name, vehicle, plate, trip status and live position. It never shows the rider's name, phone or exact pickup address. It expires when the trip ends, can be revoked, and tells search engines not to index it. It runs separately from the admin site and shares no session with it.

## 8. OWASP API Security Top 10 (2023)

| Risk | Control |
|---|---|
| API1 Object-level authorization | RLS and ownership checks in every function |
| API2 Authentication | Limited codes, short tokens, staff MFA |
| API3 Property-level authorization | Views with chosen columns; functions accept named inputs only |
| API4 Resource consumption | Limits, page sizes, upload sizes, Maps quotas |
| API5 Function-level authorization | Explicit grants and role checks; tests for each role |
| API6 Sensitive business flows | Trip, promo and code limits; cancellation blocks |
| API7 Server-side request forgery | Functions call a fixed list of hosts; no user-supplied URLs |
| API8 Misconfiguration | Advisors in CI, revoked default privileges, web security headers. The script policy still allows inline scripts and must use nonces before a page shows user data |
| API9 Inventory | One exposed schema; CI compares it with an approved list |
| API10 Third-party APIs | Validate, time out and limit Google and provider responses |

## 9. OWASP MASVS

| Group | Control |
|---|---|
| STORAGE | Tokens in secure storage; no sensitive logs; no sensitive data in backups |
| CRYPTO | Platform cryptography only |
| AUTH | Server-side checks; secure session handling |
| NETWORK | TLS only; cleartext disabled. Certificate pinning is not planned because a failed rotation could lock users out mid-trip |
| PLATFORM | Few exported components; validated deep links; screenshots blocked on document screens |
| CODE | Dependency scanning, minimum supported version, validated input |
| RESILIENCE | Release obfuscation. Play Integrity is considered for production |
| PRIVACY | Minimal permissions, clear explanations, deletion, matching store forms |

## 10. Pipeline checks

Secret scan, dependency scan, Dart and TypeScript analysis, Supabase advisors, RLS tests, and a check that no `app` table is missing RLS. A high or critical finding fails CI, and nothing is merged unless all checks pass. Exceptions need a written reason and an expiry date.

The dependency scan reads `pubspec.lock` and `pnpm-lock.yaml`. It doesn't cover Android's Gradle dependencies yet, and it fails on any known vulnerability, whatever its severity.

## 11. Incidents

1. Contain: revoke keys or sessions, disable the feature.
2. Preserve logs and the audit trail.
3. Assess whose data was affected.
4. Notify regulators and users within the legal deadline, which the lawyer must confirm.
5. Fix, add a regression test, and write a review.

## 12. Sources

- [Law 87 of 2018, news coverage](https://www.arabnews.com/node/1298436/amp); [PDPL executive regulations, CMS summary](https://cms.law/en/are/legal-updates/egypt-s-pdpl-executive-regulations-issued-one-year-compliance-countdown-begins)
- [Google Play account deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en); [Supabase Auth rate limits](https://supabase.com/docs/guides/auth/rate-limits)
- [OWASP API Security Top 10](https://owasp.org/API-Security/editions/2023/en/0x11-t10/); [OWASP MASVS](https://mas.owasp.org/MASVS/)
