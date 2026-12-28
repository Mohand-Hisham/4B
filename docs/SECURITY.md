# 4B: Security and Privacy

Status: approved on 2026-12-26. These are planned controls. Nothing here is legal advice.

**Added in Phase 4:** trips that change only through one state machine, one winner for each trip, idempotency keys, a limit on trip requests, a block for riders who cancel often, offers without exact places or anything about the rider, and first names only between a rider and a driver. The addresses on a trip are text from the rider's app: they are cleaned of invisible and direction characters, but a modified app could send a wrong one, so the driver navigates to the point.

**Added in Phase 3:** fares worked out only in the database, quotes that last 5 minutes and work once, limits on search, prices and saved places, a map service key that only the server has, and saved places that no staff role can read.

**Added in Phase 2:** private buckets that no client can reach directly, single-path upload links, logged document views, limits on uploads and vehicle changes, photos without camera data, and document screens that can't be captured.

**Added in Phase 1:** phone sign-in with limited codes, staff roles with MFA, immediate session revocation, RLS with isolation tests, the audit log, secure session storage, and script nonces on the admin site.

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
- Supabase Auth has no limit on attempts per code, only per IP address. So the typed code is 4B's own: `redeem_login_code` counts attempts, and a right code reveals the separate one-time token that Auth accepts. An access token hook refuses any phone sign-in whose code wasn't redeemed in the last 2 minutes, so guessing Auth's token directly gains nothing. Only the newest code counts.
- A code that couldn't be delivered is withdrawn: the one before it works again, and it doesn't count as one of the 5 requests an hour. Failed deliveries have their own limit of 20 an hour for each phone.
- Someone who knows a phone number can use up its 5 attempts or its 5 requests an hour, which delays that person's sign-in. CAPTCHA before launch reduces this.
- The same hook allows passwords only for active staff. A password added to a phone account never works. Changing the phone number of an account isn't supported yet.
- Hosted projects must set the SMS code length to 10 and its expiry to 300 seconds, as in `config.jsonc`, and turn on phone confirmation and all three hooks.
- An account has a phone number or an email, never both. A database trigger enforces it, because an email link would be a way in that skips the code.
- **Known limits of Supabase Auth:** its answers reveal whether a phone number or staff email has an account. CAPTCHA and strict IP limits before launch reduce this. If the access token hook is turned off in a hosted project, passwords on phone accounts work, so the launch checklist must include trying one and seeing it refused.
- Test numbers (`OTP_TEST_PREFIX`, `OTP_TEST_CODE`) let anyone sign in as those users. They must never be set in production. They live in `supabase/functions/.env`, not in `config.jsonc`, because `supabase secrets set` uploads every secret listed there to the hosted project.
- The admin site can create drivers for testing when it has `TEST_PHONE_PREFIX` and `TEST_SIGN_IN_CODE`. It takes the same steps as the driver app and then reviews as the staff member who asked, so it has no extra rights and the audit log is complete. The page is missing without both settings, and the sign-in fails unless the server has test numbers on too. Neither may be set in production.
- Access tokens last 1 hour at most. Refresh tokens are kept in Android Keystore-backed or iOS Keychain storage.
- Roles are read from `staff`, `drivers` and `riders` tables. User-editable metadata is never used for access decisions.
- Suspending a user or revoking staff deletes their sessions. Every policy and function checks that the caller's session still exists, so an unexpired token stops working at once. A suspended person can sign in again, but only to see that they are suspended.
- Staff sign in with email, password and an authenticator app. Accounts are by invitation only. Until the admin site can invite people (Phase 8), accounts are created by hand.
- The admin site keeps the session in cookies that page scripts can't read, for at most 12 hours without a visit; the browser enforces that limit. Every page asks the database for the caller's session, role and MFA. The Supabase address and key stay on the server.
- All staff sign-ins reach Supabase Auth from the admin server's address, so they share one IP limit. Someone could use it up and block staff from signing in. This is open until Phase 9.
- **Known exception:** Supabase Auth writes the phone number, as the username, to its own request log and to `auth.audit_log_entries`. No setting to stop this was found. Tests prove that codes, tokens and passwords are absent from every log, and that phone numbers are absent from all other logs. Before launch, limit who can open Auth logs and include them in the retention review.

## 4. Limits

| Action | Limit |
|---|---|
| Request a code | 1 per 60 s and 5 per hour for each phone, plus IP and project limits |
| Fare quote | 20 per 10 min and 100 per day per user |
| Place search, and the address of a pin | 60 per 10 min and 300 per day per user, together |
| Saving a place | 60 per hour per user |
| Trip request | 5 per 10 min per user |
| Chat | 20 per min per user |
| Position report | 1 per 2 s per driver |
| Share page | 60 per min per IP |
| Upload link for a document | 40 per hour per driver |
| Vehicle change | 20 per hour per driver |

A request that the database refuses at the start, such as a price for a trip outside the area, doesn't count towards its limit and never reaches the map service. A request that fails later, because there is no route, no price or no answer from the map service, does count.

Phase 1 enforces the code limits for each phone in the database. The IP and project limits are Supabase Auth settings. They are raised on the local stack, and must be set for each hosted project. CAPTCHA is not set up yet and is required before real messages are sent.

Supabase's own default is 30 SMS messages per hour for the whole project, so it must be raised deliberately before launch. SOS is never blocked by a limit; repeated presses update the same incident.

## 5. Driver documents

- Only operations and super admin, with MFA, can open a photo. Each opened side is written to `audit_log`, and so is each view of a driver's page. Drivers can't open a photo after sending it.
- The app draws every photo again before sending it, which removes the location and other data that the camera wrote in the file. The server doesn't check this, so a modified app could still send it.
- The copy that the camera or the photo picker leaves on the phone is deleted after use. Android blocks screenshots and the recent-apps preview on the document screens.
- The admin site accepts only `image/jpeg` from Storage, and serves it with a policy that lets it load and run nothing.
- Signed links appear in the request logs of Storage and its gateway. A view link stops working after 60 seconds. An upload link lasts 2 hours, which Supabase fixes, but accepts one file and then nothing more.
- The bucket checks the type that the sender declares, not the content. A file that isn't a photo simply doesn't display.
- Replaced and unused files stay in Storage until Phase 9 adds their deletion.

## 6. Secrets and keys

- Apps contain only the Supabase address and publishable key. The map needs no key. Anything in an app can be extracted, so none of it is treated as secret.
- `GEOAPIFY_KEY` is stored only in Edge Function secrets. Geoapify wants it in the address of each request, so an error from the map service is replaced by one that names only the step that failed.
- `MAPS_PROVIDER=fake` makes places and routes up, so every price would be wrong. It must never be set in production, and neither may the sample area and prices in `supabase/seed` be loaded there.
- Supabase secret keys, FCM credentials, provider keys and signing files are stored in the relevant secret store, never in git.
- CI uses separate, limited credentials for staging and production, and scans every change for secrets.
- A leaked key is revoked first and investigated second.

## 7. Privacy and retention

**Collected:** phone, name, photo, trip details, location during use, chat, ratings, saved places, names and phone numbers of trusted contacts, device push token. Drivers also provide their full name, date of birth, area, identity, licence, vehicle and criminal record documents.

**Location rules**

- Rider app: only while the app is in use.
- Driver app: while online, with a permanent notification. Used by the server for matching.
- Riders see a driver's position only during their own active trip. Drivers see the pickup point and address only after accepting a trip, and never the rider's live position. An offer says how far the pickup is and names the district of the destination.
- The rider app asks for the location when the rider chooses to share it, and works without it. The position is used for the map, as a suggested pickup and to put nearby search results first. It isn't stored, except as the start of a trip that the rider asks a price for or as a place they save. The server reuses map answers from memory for 10 minutes. They hold the search text and points, but not who asked.
- Trails are recorded only during trips. Retention periods are in [DATABASE.md](DATABASE.md#8-retention).

**What other companies receive**

- **Geoapify** gets the search text, a position rounded to about 1 km, the exact point whose address is needed, and both ends of a trip to price. Our server asks, so it doesn't get the rider's identity or IP address.
- **OpenFreeMap** gets the IP address of the phone and the part of the map on screen, because the app downloads the tiles directly.

The final privacy policy must name both.

**Conflict to resolve before launch**

You chose to delete trails after 30 days. News coverage of Law 87 of 2018 reports that licensed ride-hailing companies must keep user data for 180 days and provide it to security authorities on request. I haven't found the law's executive regulations, so I can't say whether trails are included. Egypt's data protection law (151 of 2020) also has executive regulations, issued in late 2025, with a one-year period to comply.

- Demo: 30 days, with test users only.
- Launch: a lawyer decides. If longer storage is required, older trails move to a restricted archive that support and operations staff can't open, and the privacy policy says so.
- The lawyer should also cover sensitive data (criminal records), hosting data outside Egypt, and required licences.

**Account deletion**

1. Available in the app and on a public web page, as Google Play requires.
2. Not possible during an active trip.
3. Signs the user out everywhere, then removes personal details, documents, contacts, saved places, devices and photos within 30 days.
4. Trip and money records that must be kept lose the user's identity where the law allows. Outstanding debt doesn't block deletion.
5. The privacy policy lists what is kept and why.

## 8. Public trip sharing

The link contains a random 256-bit token, and only its hash is stored. The page shows the driver's first name, vehicle, plate, trip status and live position. It never shows the rider's name, phone or exact pickup address. It expires when the trip ends, can be revoked, and tells search engines not to index it. It runs separately from the admin site and shares no session with it.

## 9. OWASP API Security Top 10 (2023)

| Risk | Control |
|---|---|
| API1 Object-level authorization | RLS and ownership checks in every function |
| API2 Authentication | Limited codes, short tokens, staff MFA |
| API3 Property-level authorization | Views with chosen columns; functions accept named inputs only |
| API4 Resource consumption | Limits, page sizes, upload sizes, cached map answers |
| API5 Function-level authorization | Explicit grants and role checks; tests for each role |
| API6 Sensitive business flows | Trip, promo and code limits; cancellation blocks |
| API7 Server-side request forgery | Functions call a fixed list of hosts; no user-supplied URLs |
| API8 Misconfiguration | Advisors in CI, revoked default privileges, web security headers. The admin site uses script nonces; styles still allow inline code. The share site still allows inline scripts and must change before it shows trip data |
| API9 Inventory | One exposed schema; CI compares it with an approved list |
| API10 Third-party APIs | Validate, time out and limit map service and provider responses. Hidden characters are removed from place names |

## 10. OWASP MASVS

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

## 11. Pipeline checks

Secret scan, dependency scan, Dart and TypeScript analysis, Supabase advisors, RLS tests, and a check that no `app` table is missing RLS. A high or critical finding fails CI, and nothing is merged unless all checks pass. Exceptions need a written reason and an expiry date.

The dependency scan reads `pubspec.lock` and `pnpm-lock.yaml`. It doesn't cover Android's Gradle dependencies or the Edge Function's `deno.lock` yet, and it fails on any known vulnerability, whatever its severity.

## 12. Incidents

1. Contain: revoke keys or sessions, disable the feature.
2. Preserve logs and the audit trail.
3. Assess whose data was affected.
4. Notify regulators and users within the legal deadline, which the lawyer must confirm.
5. Fix, add a regression test, and write a review.

## 13. Sources

- [Law 87 of 2018, news coverage](https://www.arabnews.com/node/1298436/amp); [PDPL executive regulations, CMS summary](https://cms.law/en/are/legal-updates/egypt-s-pdpl-executive-regulations-issued-one-year-compliance-countdown-begins)
- [Google Play account deletion](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en); [Supabase Auth rate limits](https://supabase.com/docs/guides/auth/rate-limits)
- [OWASP API Security Top 10](https://owasp.org/API-Security/editions/2023/en/0x11-t10/); [OWASP MASVS](https://mas.owasp.org/MASVS/)
