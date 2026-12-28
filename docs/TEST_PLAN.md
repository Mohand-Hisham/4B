# 4B: Test Plan

Status: approved on 2026-12-26. T-AUTH-1 to T-AUTH-3 and T-RLS-1 to T-RLS-4 exist for the Phase 1 tables, and T-UI-1 covers every app screen so far. Playwright covers admin sign-in, MFA, roles and revoked staff. Phase 2 adds T-DOC-1, T-DOC-2, the driver part of T-ADM-1, and the driver pages of the admin site in Playwright. T-DOC-2 tests the rule that going online will use, because going online itself arrives in Phase 5. Phase 3 adds T-FARE-1, T-FARE-2, T-RLS-1 to T-RLS-4 for its tables, and the rider app's part of T-LOC-1: denied, turned off, vague and old positions. T-FARE-2 tests the function that a trip request will use, because requesting arrives in Phase 4. T-MAP-1 searches the built apps for the key and for the map service's address (`sh tool/scan.sh app`), and checks errors and logs in the function tests. `FourBMap` itself has no automated widget test, because the map needs a real device; the phone test opens it. Phase 4 adds T-STATE-1 and T-STATE-2, T-CONC-1 and T-CONC-2, T-IDEM-1 and T-IDEM-3, T-MATCH-1 to T-MATCH-4, the trip part of T-IDEM-2, and T-RLS-1 to T-RLS-4 for its tables. `010_trip_places.test.sql` covers addresses, districts and what an offer may show. T-E2E-1 runs through the API up to completion (`tests/trip_api.test.mjs`); payment and rating join in Phases 6 and 7. The tests write driver positions with SQL, because going online arrives in Phase 5.

## 1. Rules

- A test is never skipped, deleted or weakened to make a build pass. If a test is wrong, the fix is explained in the pull request.
- "Passed" is claimed only with real output from that run.
- Every bug fix starts with a test that fails.
- Database behaviour is tested on real Postgres, not on mocks.
- Each phase report lists what was mocked and what wasn't tested.

## 2. Layers

| Layer | Tool | Covers |
|---|---|---|
| Unit | `dart test`, Vitest | Money, state logic, parsing, controllers |
| Widget | `flutter test` | Screens in Arabic and English, errors, large text |
| Database | pgTAP through `supabase test db` | Constraints, functions, RLS, grants |
| Concurrency | `tests/trip_races.test.mjs`, with a real connection for each person | Races that a single connection can't reproduce |
| Edge Functions | Deno tests with a fake map service and fake message providers | Validation, limits, failures |
| Integration | Flutter `integration_test` on a real Android phone, and on an emulator in CI, where they run again only if the emulator lost its connection | Key flows against the local stack |
| Admin | Playwright | Roles, approvals, pricing, disputes |
| End to end | Trip simulator with a simulated rider and driver | A full trip through the real API |

## 3. Test catalogue

| ID | Test |
|---|---|
| T-RLS-1 | For every table: users A and B can't read each other's rows |
| T-RLS-2 | For every table: `anon` and `authenticated` can't write directly |
| T-RLS-3 | Every staff role matches the access table in DATABASE.md, with and without MFA |
| T-RLS-4 | Every table in `app` has RLS on; no unexpected function is exposed |
| T-RLS-5 | Realtime: outsiders and previous drivers can't join a trip topic |
| T-STATE-1 | Every from/to pair of the 7 statuses, by every actor: only listed transitions succeed |
| T-STATE-2 | Rider cancels as a driver accepts: one consistent result |
| T-CONC-1 | 50 drivers accept one trip at once, repeated 100 times: exactly one wins each time |
| T-CONC-2 | One driver accepts two trips at once: only one succeeds |
| T-CONC-3 | The last promo use is requested 20 times at once: used once |
| T-IDEM-1 | The same trip request sent 20 times at once creates one trip |
| T-IDEM-2 | Repeated completion or cash confirmation adds no ledger entry |
| T-IDEM-3 | The same key with different input is rejected |
| T-MATCH-1 | Only eligible drivers get offers; batches, radius and expiry follow the settings |
| T-MATCH-2 | No drivers for 180 s ends as `no_drivers_found` |
| T-MATCH-3 | A driver who cancels is excluded; the trip searches again, and ends after the third driver who cancels |
| T-MATCH-4 | An expired offer can't be accepted, even when the cron job is stopped |
| T-FARE-1 | Fare, waiting, rounding and discount examples, including boundaries |
| T-FARE-2 | Expired, used, altered or another user's quote is rejected |
| T-FARE-3 | A destination change applies only after the rider accepts |
| T-LEDG-1 | The 100/20/10 example gives +10.00; 1,000 random trips keep balance equal to ledger |
| T-LEDG-2 | Reaching the debt limit blocks going online but not the current trip |
| T-LEDG-3 | Settlements and reversals are correct; old entries can't be changed |
| T-AUTH-1 | Code expiry, attempts, resend, limits, and WhatsApp to SMS fallback |
| T-AUTH-2 | Tokens are absent from logs and plain storage |
| T-AUTH-3 | Suspended users and revoked staff lose access |
| T-DOC-1 | Documents can't be opened by others, and links expire |
| T-MAP-1 | The key of the map service is absent from the built apps, the logs and every answer to an app |
| T-DOC-2 | Unapproved drivers, vehicle changes waiting for review and expired documents block going online. Rejected drivers can't resubmit; staff can change that decision |
| T-LOC-1 | Denied, disabled, stale and implausible GPS are handled |
| T-LOC-2 | No position is shared before or after the trip |
| T-REC-1 | Lost network and killed apps recover at each trip status |
| T-SAFE-1 | SOS reaches staff, and repeated presses keep one incident |
| T-SAFE-2 | Share links work, expire and reveal only the allowed fields |
| T-CHAT-1 | Chat works only between the current pair and only during the trip |
| T-RATE-1 | One rating each, on completed trips, within 7 days |
| T-ADM-1 | Each staff action checks the role and writes the audit log |
| T-RET-1 | Retention deletes expired data and keeps disputed data |
| T-DEL-1 | Account deletion removes or anonymizes the listed data |
| T-UI-1 | Main screens pass in RTL, LTR and 200% text, in light and dark from Phase 1.5, with screen reader labels |
| T-DES-1 | Theme values match `docs/DESIGN.md`, and each new or changed mobile screen is compared with its frame in `docs/design` on a real phone, with differences listed |
| T-E2E-1 | Full simulated trip: request, accept, arrive, start, complete, pay, rate |
| T-LOAD-1 | 100 simulated drivers and 20 active trips meet the PRD targets |
| T-OPS-1 | Restore a backup and roll back a release on staging |
| T-SEC-1 | OWASP MASVS and API review, with findings recorded |

## 4. Coverage of requirements

| Requirements | Phase | Tests |
|---|---|---|
| ACC-1, ACC-2 | 1 | T-AUTH-1, T-AUTH-2, T-RLS-1 |
| ACC-3, QLT-1 | 0 onwards | T-UI-1 |
| QLT-2 | 1.5 onwards | T-DES-1 |
| ACC-6 | 1.5 | T-UI-1, T-DES-1 |
| ACC-7 | 7 | New test for the setting |
| RID-13 | 3 | T-RLS-1, T-UI-1, T-DES-1 |
| RID-14, DRV-11 | 8 | T-RLS-1, T-ADM-1 |
| DRV-12 | 5 | New test for the setting |
| ACC-4 | 9 | T-DEL-1 |
| ACC-5 | 1 | T-RLS-1 |
| RID-1, RID-2 | 3 | T-LOC-1, T-FARE-1 |
| RID-3 | 4 | T-IDEM-1 |
| RID-4 | 5 | T-LOC-2, T-E2E-1 |
| RID-5 | 4 | T-STATE-1, T-STATE-2 |
| RID-6 | 5 | T-RLS-1, T-E2E-1 |
| RID-7 | 7 | T-RATE-1 |
| RID-8, ADM-8 | 7 | T-SAFE-1 |
| RID-9 | 7 | T-SAFE-2 |
| RID-10, PAY-6 | 6 | T-CONC-3, T-FARE-1, T-LEDG-1 |
| RID-11 | 7 | T-CHAT-1 |
| RID-12 | 5 | T-FARE-3 |
| DRV-1, DRV-2, ADM-1 | 2 | T-DOC-1, T-DOC-2, T-ADM-1 |
| DRV-3 | 2, 6 | T-DOC-2, T-LEDG-2 |
| DRV-4 | 4 | T-MATCH-1, T-MATCH-4 |
| DRV-5 | 5 | Manual check on a real phone |
| DRV-6 | 4, 5 | T-STATE-1, T-E2E-1 |
| DRV-7 | 6 | T-LEDG-1 |
| DRV-8 | 4 | T-MATCH-3 |
| DRV-9 | 6 | T-IDEM-2 |
| DRV-10 | 7 | T-RATE-1, T-SAFE-1, T-CHAT-1 |
| TRP-1 | 4 | T-STATE-1 |
| TRP-2 | 4 | T-CONC-1, T-CONC-2 |
| TRP-3 | 4, 6 | T-IDEM-1, T-IDEM-2, T-IDEM-3 |
| TRP-4 | 4 | T-MATCH-1 |
| TRP-5 | 4 | T-MATCH-2 |
| TRP-6 | 5 | T-REC-1 |
| TRP-7 | 5 | T-LOC-1 |
| PAY-1 | 3 | T-FARE-1, T-FARE-2 |
| PAY-2 | 6 | T-IDEM-2 |
| PAY-3 | 6 | T-LEDG-1 |
| PAY-4 | 6 | T-LEDG-2 |
| PAY-5 | 6 | T-LEDG-3 |
| ADM-2, ADM-3, ADM-4, ADM-5, ADM-6 | 8 | T-ADM-1 |
| ADM-7 | 1, 8 | T-RLS-3, T-AUTH-3 |
| SEC-1 | 1 onwards | T-RLS-1, T-RLS-2, T-RLS-3, T-RLS-4 |
| SEC-2 | 0 onwards | T-AUTH-2, T-MAP-1, secret scan |
| SEC-3 | 1, 3, 4 | T-AUTH-1, T-FARE-2, T-IDEM-3 |
| SEC-4 | 2 | T-DOC-1 |
| SEC-5 | 5 | T-LOC-2, T-RLS-5 |
| SEC-6 | 9 | T-RET-1 |
| SEC-7 | 9 | T-SEC-1 |
| OPS-1, OPS-2 | 0 | CI output, deliberately broken check |
| OPS-3 | 9 | T-OPS-1 |
| OPS-4 | 9 | T-LOAD-1, test alerts |
| OPS-5 | 9, 11 | Store checklist |
| OPS-6 | 10 | Codemagic build, real iPhone trip |

## 5. Table isolation tests

T-RLS-1 to T-RLS-4 run from one list containing every table in `app`. The test fails if a table exists in the database but not in the list, so a new table can't be added without tests.

## 6. CI gates

Nothing is merged unless every check passes on the latest commit. GitHub branch protection enforces this from Phase 0, and whoever merges must still check first.

| On every pull request | On merge to `main` |
|---|---|
| Formatting, analysis, import rules | Everything on the left |
| Unit and widget tests | Staging deployment and smoke test |
| Android builds and integration tests | |
| Database rebuild, pgTAP, concurrency tests | |
| Edge Function and admin tests | |
| T-E2E-1 through the API | |
| Secret, dependency and advisor scans | |

Android integration tests run on every pull request, which is stricter than first planned: a broken app is found before the merge, not after.

Branch protection requires one check, `All checks`. It passes only if every other job succeeded, because GitHub alone treats a skipped job as passing.

Gates start with the code they test: staging arrives in Phase 9.

Coverage targets are 90% for `packages/domain` and 80% for other logic. Coverage is a guide; the catalogue above is the requirement.

## 7. Not proven by automated tests

Widget tests replace the map with a plain box, because the real one needs a phone. Its colours are tested as data.

The screen comparison in T-DES-1 is done by eye. Only its check of theme values is automated.

Real GPS and battery use, maker-specific Android background limits, WhatsApp and SMS delivery in Egypt, how close the routes and times of Geoapify come to real Cairo traffic, search quality in Arabic, whether OpenFreeMap keeps working (it promises nothing), and staff response to SOS. These need the field checks in Phases 5, 9 and 11.
