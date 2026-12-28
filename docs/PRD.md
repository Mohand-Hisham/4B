# 4B: Product Requirements

Status: approved on 2026-12-26. [ROADMAP.md](ROADMAP.md) shows what is built.

## 1. Summary

4B is a ride-hailing service for Cairo, Egypt, with a rider app, a driver app and a web admin dashboard. It starts as a portfolio/demo project built to production standards. It must not carry real passengers until the production gate in [ROADMAP.md](ROADMAP.md) is complete.

Branding, copy and design are original. The brand colour is hibiscus, with rounded shapes, one typeface for both languages and friendly Egyptian Arabic. [DESIGN.md](DESIGN.md) defines how the apps look; this document decides what they do. The web apps still use the earlier teal and amber.

## 2. Users

| User | Goal |
|---|---|
| Rider | Get a ride at a known price and feel safe |
| Driver | Receive nearby trips, keep a predictable share, know what they owe |
| Operations staff | Approve drivers, watch live trips, respond to SOS |
| Support staff | Resolve disputes and account problems |
| Finance staff | Manage pricing and promos, record settlements |
| Super admin | Manage staff and settings |

## 3. Scope

**In version 1:** Economy car, Comfort car and motorbike; upfront fares; cash; promo codes; in-app chat; ratings; SOS; trip sharing; Arabic and English; Android.

**Not in version 1:** card payments, surge pricing, scheduled rides, multiple stops, phone calls or masked numbers, tips, tuk-tuks, pooled rides, automated identity checks, cities other than Cairo. iOS follows in Phase 10.

## 4. Requirements

### Accounts

| ID | Requirement |
|---|---|
| ACC-1 | Sign in with an Egyptian mobile number and a one-time code. WhatsApp is tried first, then SMS. Dev and staging use test numbers. |
| ACC-2 | One phone number can hold separate rider and driver profiles. |
| ACC-3 | Arabic (RTL) and English, switchable in the app. Arabic is the default when the device language is Arabic. A welcome screen offers the choice before sign-in. |
| ACC-4 | Users can delete their account in the app and through a public web page. |
| ACC-5 | Consent to the terms and privacy policy is recorded with its version and time. |
| ACC-6 | Light and dark themes. The app follows the device until the user chooses one in Settings. |
| ACC-7 | Turn trip update notifications on or off. |

### Rider

| ID | Requirement |
|---|---|
| RID-1 | Set pickup and destination by search or map pin, including when location permission is denied. |
| RID-2 | See an upfront price for each available vehicle type before requesting. |
| RID-3 | Request a trip. Tapping twice or retrying never creates two trips. |
| RID-4 | See the assigned driver's name, photo, vehicle, plate, rating and live position. |
| RID-5 | Cancel before the trip starts, with no fee. Repeat abuse leads to a temporary block. |
| RID-6 | See trip history with fare details. |
| RID-7 | Rate the driver once, within 7 days of a completed trip. |
| RID-8 | Use SOS during a trip: open the emergency dialer, alert 4B staff, offer to notify trusted contacts. |
| RID-9 | Share a live trip link that stops working when the trip ends. |
| RID-10 | Apply a promo code and see the discount before requesting. |
| RID-11 | Chat with the driver during an active trip. Phone numbers stay hidden. |
| RID-12 | Change the destination and accept the new price before it applies. |
| RID-13 | Save places such as home and work, and choose them as a pickup or destination. |
| RID-14 | Report a problem with a past trip, which opens a dispute for support staff. |

### Driver

| ID | Requirement |
|---|---|
| DRV-1 | Complete onboarding with personal and vehicle details, and save progress. |
| DRV-2 | Upload documents, see each one's review status, and replace rejected or expiring ones. |
| DRV-3 | Go online only when approved, with an approved vehicle, with valid documents, below the debt limit and with no unconfirmed cash. |
| DRV-4 | Receive an offer showing pickup distance, destination area, fare and net earnings. Accept or reject within 15 seconds. |
| DRV-5 | Open turn-by-turn navigation in Google Maps for pickup and destination. |
| DRV-6 | Mark arrived, start and complete the trip. |
| DRV-7 | See earnings, commission, promo credits and balance by day and by trip. |
| DRV-8 | Cancel before the trip starts with a reason. The rider's trip returns to searching. |
| DRV-9 | Confirm the cash collected or report non-payment. |
| DRV-10 | Rate the rider, use SOS and chat, under the same rules as riders. |
| DRV-11 | Report a problem with a past trip, under the same rules as riders. |
| DRV-12 | Turn the trip offer sound on or off. |

### Trips and matching

| ID | Requirement |
|---|---|
| TRP-1 | Trip status changes only through the server-side state machine. Invalid transitions are rejected and logged. |
| TRP-2 | Exactly one driver can win a trip, however many accept at once. |
| TRP-3 | Trip, transition and payment requests are idempotent. |
| TRP-4 | Offer to batches of 3-5 nearby eligible drivers of the right vehicle type, widening the radius each round. |
| TRP-5 | After 180 seconds without a driver, end as `no_drivers_found` and offer a retry. |
| TRP-6 | Recover the correct screen and state after lost network, a killed app or a restarted phone. |
| TRP-7 | Handle denied, disabled, stale or implausible GPS without corrupting the trip. |

### Fares and payments

| ID | Requirement |
|---|---|
| PAY-1 | The server alone calculates fares. The final price equals the quote plus any waiting fee or accepted destination change. |
| PAY-2 | Payment goes through a `PaymentProvider` interface. Cash is the only version 1 implementation. |
| PAY-3 | Commission is 10% by default, configurable, and saved on each trip. |
| PAY-4 | A driver whose debt reaches the limit cannot go online or accept trips. A trip in progress is unaffected. |
| PAY-5 | Finance staff record driver settlements. Corrections are new entries, never edits. |
| PAY-6 | 4B funds promos. The driver earns the same as without the promo. |

### Admin

| ID | Requirement |
|---|---|
| ADM-1 | Find a driver by name. Review documents, then approve, reject with a reason, or suspend a driver. Review vehicle changes: the driver can't go online until staff approve them. Change the decision on a rejected driver, withdraw the approval of a vehicle or document, or approve a rejected one after all, with a reason. |
| ADM-2 | View live trips on a map and a list. Cancel a trip with a required reason. |
| ADM-3 | Manage versioned pricing, promo codes and settings. |
| ADM-4 | Search users, and suspend or restore accounts. |
| ADM-5 | Open, assign and resolve disputes using trip events, chat and trail. |
| ADM-6 | Every staff change, and every view of sensitive data, is recorded in an audit log that cannot be edited. |
| ADM-7 | Four roles (`super_admin`, `operations`, `support`, `finance`), all requiring MFA. |
| ADM-8 | An SOS queue with live location, acknowledgement and resolution notes. |

### Security, quality and operations

| ID | Requirement |
|---|---|
| SEC-1 | Row Level Security on every table, with tests proving isolation. |
| SEC-2 | No secrets in apps or git. The key of the map service stays on the server. Tokens use secure device storage. |
| SEC-3 | Rate-limit codes, quotes and trip requests. Validate all input on the server. |
| SEC-4 | Driver documents are in private storage and opened through short-lived signed URLs. |
| SEC-5 | Riders see a driver's location only during their own active trip. |
| SEC-6 | Retention periods are enforced by scheduled jobs. |
| SEC-7 | Review against OWASP MASVS and the OWASP API Security Top 10. |
| QLT-1 | Usable with screen readers, large text and RTL, with tap targets of at least 48 dp. |
| QLT-2 | Rider and driver screens follow [DESIGN.md](DESIGN.md), using shared values and components from `packages/design_system`. |
| OPS-1 | Separate dev, staging and production configuration. |
| OPS-2 | CI runs analysis, tests and security scans on every pull request. Nothing is merged unless all checks pass. GitHub branch protection enforces this once Phase 0 sets it up. |
| OPS-3 | Versioned migrations, tested backups and a rehearsed rollback. |
| OPS-4 | Monitoring and alerts for errors, matching failures, SOS and ledger mismatches. |
| OPS-5 | Store checklist, including location and privacy declarations. |
| OPS-6 | iOS builds and releases through Codemagic. |

## 5. Edge cases

| Situation | What the user experiences |
|---|---|
| Request sent, network lost before the reply | The app retries with the same key and shows the one trip that exists |
| Rider app killed mid-trip | On reopening, the app loads the active trip and goes to its screen |
| Driver app killed mid-trip | The trip stays active. The rider sees "last seen" and staff are alerted after 3 minutes |
| Rider denies location | Manual search and map pin still work |
| Driver denies location | Cannot go online; the app explains why and links to settings |
| No drivers found | A clear message, a retry button, and no charge |
| Rider cancels as a driver accepts | The first committed action wins; the other person sees the true state |
| Driver cancels before pickup | The rider sees "finding another driver"; that driver isn't offered the trip again |
| Rider doesn't show up | After 10 minutes the driver can cancel as a no-show |
| Rider refuses to pay | The driver reports it, a dispute opens and staff review the commission |
| Quote expires | The app says that the time ran out and gets new prices when the rider asks. From Phase 5, the rider also confirms a changed price before the request is sent |
| Pickup or destination outside the service area | The app says so when the place is checked on the map, and offers to choose another. The phone's own position, and a pin whose address couldn't be looked up, are checked when the price is asked for, before any price shows |
| Search or prices unavailable | The app says why. Prices have a "Try again" button; a search runs again when the rider types or presses search. The app never guesses a price |
| Document expires while online | A trip in progress finishes, then the driver goes offline |

## 6. Success measures

- No double-assigned trips and no ledger mismatches in any test or staging run.
- The simulated full trip passes in CI on every merge.
- At pilot load (100 drivers online), 95% of offers reach the driver app within 3 seconds on staging.
- The app shows the correct trip within 5 seconds of reopening on a normal connection.

## 7. Defaults to confirm

These are my choices, not yours. All numbers are settings that can be changed without a release.

| Default | Value |
|---|---|
| Offer time; batch size; total search time | 15 s; 4 drivers; 180 s |
| Search radius by round | 2 km, 4 km, then 6 km for all later rounds |
| Free waiting; no-show after | 5 min; 10 min |
| Most waiting that is charged | 10 min, after the free time |
| Driver debt limit | EGP 300 |
| Rider block | 5 cancellations after acceptance in 24 h leads to a 2 h block |
| Quote validity | 5 min |
| Cash rounding | Fares and waiting fees rounded to whole EGP |
| Driver navigation | Opens the Google Maps app |
| Minimum age | 18 for riders and 21 for drivers, pending legal review |

Real prices are not set. The local database uses sample prices and a sample service area, clearly marked as such, and staging will too. The rider app says that they are test prices.

## 8. Open issues

1. **Location retention may conflict with the law.** You chose 30 days. News coverage of Egypt's Law 87 of 2018 reports that licensed ride-hailing companies must keep user data for 180 days. The demo uses 30 days. Before launch, a lawyer must confirm what applies. See [SECURITY.md](SECURITY.md#7-privacy-and-retention).
2. Licensing for private cars, and especially motorbikes, needs legal review.
3. SOS must not promise a staff response until people are actually on duty.
