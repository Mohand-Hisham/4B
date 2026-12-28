# 4B: Database

Status: approved on 2026-12-26. Phase 1 created `app_settings`, `audit_log`, `consents`, `drivers`, `login_codes`, `profiles`, `riders` and `staff`. Phase 2 created `vehicles`, `driver_documents` and `rate_limits`. Phase 3 created `service_areas`, `pricing_rules`, `fare_quotes` and `saved_places`. Phase 4 created `trips`, `trip_events`, `trip_offers`, `driver_presence`, `idempotency_keys` and `districts`. The other tables are still planned. Column lists show the important fields, not every timestamp.

## 1. Schemas

| Schema | Reachable by clients | Contents |
|---|---|---|
| `api` | Yes, the only one | Views and thin functions |
| `app` | No | All tables, with RLS |
| `private` | No | Privileged functions and internal helpers |

- Views use `security_invoker = true`, so RLS still applies to the caller.
- `api` functions run as the caller and pass to a `private` function. Privileged `private` functions set an empty `search_path` and check `auth.uid()` first.
- Default privileges are revoked, including `EXECUTE` from `PUBLIC`. Every grant is explicit, including for `service_role` and for helper functions used by RLS policies.
- Clients have `USAGE` on `api` only. This works because `api` functions use SQL-standard bodies, which Postgres resolves when they are created, so callers need only `EXECUTE` on the `private` function behind each one.
- Clients never get `INSERT`, `UPDATE` or `DELETE` on `app` tables. All changes go through functions.

## 2. Conventions

- **Money:** `numeric(12,2)` in EGP. Views return it as text, so no client reads it as a floating-point number. Rates are `numeric(5,4)`, so 10% is `0.1000`.
- **IDs:** `uuid`, except high-volume append-only tables, which use `bigint` identity.
- **Time:** `timestamptz`, always set by the server.
- **Places:** `geography(Point, 4326)` with a GiST index where searched.
- **Extensions:** PostGIS and `btree_gist` live in the `extensions` schema.
- **Fixed values:** `text` with a check constraint, which is easier to migrate than an enum.
- Every foreign key has an index.

## 3. Tables

### People

| Table | Key fields and rules |
|---|---|
| `profiles` | `id` = auth user, `display_name`, `locale`, `photo_path`, `deleted_at`. Phone stays in `auth.users` |
| `riders` | `user_id`, `status` (`active`, `suspended`), `blocked_until`, `rating_avg` |
| `drivers` | `user_id`, `status` (`draft`, `submitted`, `approved`, `rejected`, `suspended`), `suspended_from` (the status to restore), `full_name`, `date_of_birth`, `area` (from a fixed list), `submitted_at`, `approved_at`, `review_note` (why staff rejected it or sent it back), `rating_avg` |
| `staff` | `user_id`, `role` (`super_admin`, `operations`, `support`, `finance`), `active` |
| `vehicles` | `driver_id`, `type` (`economy`, `comfort`, `motorbike`), `make_model`, `year`, `colour`, `plate`, `status` (`pending`, `approved`, `rejected`, `replaced`), `reviewed_by`, `reject_reason`. One vehicle per driver that isn't replaced; an approved plate is unique |
| `driver_documents` | `driver_id`, `vehicle_id` (vehicle licence only), `kind` (`national_id`, `driving_licence`, `vehicle_licence`, `criminal_record`, `photo`), `storage_path`, `back_storage_path`, `status` (as for vehicles), `issued_on` (criminal record only), `expires_on`, `reviewed_by`, `reject_reason`. For each kind, one approved and one that is pending or rejected |
| `trusted_contacts` | `user_id`, `name`, `phone`. Maximum 3 |
| `saved_places` | `rider_id`, `kind` (`home`, `work`, `other`), `name` (only for `other`), `place_id` (null when the map service gave none, as for a pin without an address), address and location. One home and one work per rider, 20 places in all. No staff role can read it |
| `devices` | `user_id`, `app`, `push_token` (unique), `trip_updates`, `last_seen_at` |
| `consents` | `user_id`, `document`, `version`, `accepted_at`. Append-only |
| `deletion_requests` | `user_id`, `status`, `requested_at`, `completed_at` |
| `login_codes` | `phone_hash`, `code_hash`, `sealed_token`, `attempts`, `expires_at`, `redeemed_at`, `discarded_at` (not delivered). One row for each code request. Holds no readable code, token or phone number |

### Configuration

| Table | Key fields and rules |
|---|---|
| `service_areas` | `name_ar`, `name_en`, `boundary`, `active`. Riders can't read it; `points_in_area` answers for given points |
| `districts` | `service_area_id`, `name_ar`, `name_en`, `centre`. A place belongs to the nearest centre of its area, within 8 km (`district_within_m`). There are no borders, so a name near an edge is approximate |
| `pricing_rules` | `service_area_id`, `vehicle_type`, `base`, `per_km`, `per_min`, `minimum`, `waiting_per_min`, `commission_rate`, `effective_from`, `effective_to`. Versions can't overlap. Nothing in a version can change except its end, which can't be set in the past. A version that has ended can't be extended or reopened; add a new one |
| `app_settings` | `key`, `value`, `updated_by`. Holds the limits listed in the PRD |
| `promo_codes` | `code` (unique, case-insensitive), `kind` (`percent`, `fixed`), `value`, `max_discount`, `starts_at`, `ends_at`, `total_limit`, `per_rider_limit`, `active` |

### Trips

| Table | Key fields and rules |
|---|---|
| `fare_quotes` | `rider_id`, `vehicle_type`, pickup, destination, distance, duration, `fare`, `pricing_rule_id`, `expires_at`, `used_at`. Nothing in it can change except `used_at`, once. Phase 5 adds `purpose` and `trip_id` for destination changes |
| `trips` | `rider_id`, `driver_id`, `vehicle_id`, `quote_id`, `status`, `assignment_no`, `redispatch_count`, `search_round`, `searching_since`, pickup, destination, `pickup_area_id`, `destination_area_id`, `pickup_district_id`, `destination_district_id` (null when none is near), `pickup_address`, `destination_address` (null for a pin without one), distance, duration, `fare`, `waiting_per_min`, `waiting_fee`, `discount`, `commission_rate`, `commission`, `total_due`, one time per status, `cancelled_by` (`rider`, `driver`, `admin`), `cancel_reason`, `flags` (`arrived_far`, `completed_far`). `total_due` is worked out by the database. The amounts are fixed once the trip ends |
| `trip_events` | `trip_id`, `from_status`, `to_status`, `actor_id`, `actor_role`, `reason`, `created_at`. Append-only |
| `trip_offers` | `trip_id`, `driver_id`, `round`, `pickup_distance_m`, `status` (`pending`, `accepted`, `rejected`, `expired`, `superseded`), `expires_at` |
| `driver_presence` | `driver_id`, `is_online`, `location`, `heading`, `accuracy_m`, `seen_at`. Latest position only. Phase 5 adds the functions that write it |
| `trip_locations` | `trip_id`, `driver_id`, `location`, `recorded_at`. Append-only |
| `idempotency_keys` | (`user_id`, `operation`, `key`) as primary key, `request_hash`, `response`, `expires_at` |

### Money

| Table | Key fields and rules |
|---|---|
| `payments` | `trip_id` (unique), `method` (`cash`), `amount`, `status` (`pending`, `collected`, `reported_unpaid`, `waived`) |
| `driver_ledger_entries` | `driver_id`, `trip_id`, `settlement_id`, `kind` (`commission`, `promo_credit`, `settlement`, `adjustment`), `amount` (signed), `reverses_id`. Append-only |
| `driver_balances` | `driver_id`, `balance`. Changed only in the same transaction as its ledger entry |
| `settlements` | `driver_id`, `amount`, `direction` (`driver_paid`, `company_paid`), `method`, `reference`, `recorded_by` |
| `promo_redemptions` | `promo_id`, `rider_id`, `trip_id` (unique), `discount`, `status` (`reserved`, `used`, `released`) |

### Safety, support and system

| Table | Key fields and rules |
|---|---|
| `chat_messages` | `trip_id`, `assignment_no`, `sender_id`, `body` (1-500 characters) |
| `ratings` | `trip_id`, `rater_id`, `ratee_id`, `score` 1-5, `comment`. One per trip and rater |
| `sos_incidents` | `trip_id`, `raised_by`, `location`, `status` (`open`, `acknowledged`, `resolved`), `handled_by`, `notes` |
| `trip_shares` | `trip_id`, `created_by`, `token_hash` (unique), `expires_at`, `revoked_at` |
| `disputes` | `trip_id`, `opened_by`, `category`, `status` (`open`, `in_review`, `resolved`), `assigned_to`, `resolution` |
| `notification_outbox` | `user_id`, `kind`, `payload`, `attempts`, `next_attempt_at`, `sent_at` |
| `rate_limits` | `subject`, `action`, `window_start`, `count` |
| `audit_log` | `staff_id`, `role`, `action`, `target_type`, `target_id`, `before`, `after`, `reason`. Append-only |

## 4. Rules the database enforces

```sql
-- One active trip per rider and per driver
create unique index trips_one_active_per_rider on app.trips (rider_id)
  where status in ('searching', 'accepted', 'arrived', 'in_progress');

create unique index trips_one_active_per_driver on app.trips (driver_id)
  where status in ('accepted', 'arrived', 'in_progress');

-- One live offer per driver. A driver is offered each trip once, unless another driver
-- took it first and then cancelled
create unique index offers_one_pending_per_driver on app.trip_offers (driver_id)
  where status = 'pending';
create unique index offers_once_per_trip on app.trip_offers (trip_id, driver_id)
  where status <> 'superseded';

-- A trip earns commission and promo credit once each
create unique index ledger_once_per_trip on app.driver_ledger_entries (trip_id, kind)
  where kind in ('commission', 'promo_credit') and reverses_id is null;
```

- A check constraint requires a driver for `accepted`, `arrived`, `in_progress` and `completed`, and none for `searching`.
- `total_due = fare + waiting_fee - discount`, and no amount except a ledger entry or balance can be negative.
- A trigger rejects any status change that isn't in the state machine, even from a privileged function.
- Triggers reject `UPDATE` and `DELETE` on append-only tables. Only the retention job, using a separate role, can delete expired rows.

**Promo limits:** the promo row is locked while its uses are counted, so two requests can't take the last use. A reservation is released if the trip ends without completing.

**Idempotency:** the same key with the same input returns the saved response. The same key with different input is rejected as `idempotency_conflict`. Keys last 24 hours. A request that failed saves nothing, so its key can be used again. A second request with the same key waits for the first.

**Vehicles and documents** (Phase 2)

- A reviewed row keeps its content. A new version replaces it, and an approved document stays valid while its replacement waits for review.
- A changed vehicle blocks going online until staff approve it. A new plate also needs a new vehicle licence. Sending the same vehicle again changes nothing.
- Name, date of birth and area are fixed once the application is sent. Staff can send it back, which makes it a draft again. If the driver then changes the name or birth date, every approved document goes back to review.
- Staff can approve a driver only when the vehicle and all five documents are approved and in date.
- Staff can withdraw an approval, with a reason, even from a suspended or rejected driver. The part then counts as rejected, and a vehicle's plate is free for its new owner.
- Staff can also approve a rejected vehicle or document after all, with a reason that only the audit log keeps, unless it has expired or another approved vehicle has the plate.
- Staff can't open an application that was never sent, or a document that was replaced.
- Expiry is worked out whenever a status is read, using the date in Cairo, so no job can be late. `private.driver_blockers` lists why a driver can't go online. Phase 5 must use it.
- Every change locks the driver's row first, so a driver and a reviewer can't overtake each other.
- Settings: `driver_min_age` 21, `criminal_record_valid_months` 3, `document_warning_days` 30.

**Places and quotes** (Phase 3)

- Only `save_quotes` creates a quote, and only the server's key can call it. It checks the trip again and works out the fare from the current prices.
- `private.use_quote` marks a quote as used. It refuses another rider's, a used and an expired quote. No role can call it: `request_trip` does, inside its transaction.
- Saving home or work again replaces it. Saving a place locks the rider's row, so the limit of 20 can't be passed by saving many at once.
- The route line goes to the app and isn't stored.
- `quote_valid_seconds` is a setting, 300 by default.
- The seed has one sample area, 19 sample districts and sample prices. A database without an active area and prices answers `pickup_outside_area` or `no_prices`.

**Trips and offers** (Phase 4)

- A trip's offers change only while the trip's row is locked. The order is always trip, then driver.
- A batch skips a driver whose row another trip has locked, so two trips never wait for each other.
- Settings: `offer_seconds` 15, `offer_batch_size` 4, `search_seconds` 180, `search_radius_m` [2000, 4000, 6000], `driver_seen_seconds` 60, `free_waiting_seconds` 300, `max_paid_waiting_seconds` 600, `no_show_seconds` 600, `arrive_within_m` 300, `complete_within_m` 500, `driver_cancel_limit` 3, `rider_cancel_limit` 5, `rider_cancel_window_hours` 24, `rider_block_minutes` 120.
- Only cancellations by the rider while a driver is assigned count towards a block. They count for 24 hours, so a rider who comes back after a block and cancels again is blocked again.

## 5. Access by role

**R** = can read, — = no access. "Own" means rows belonging to the caller. All writes go through functions. Staff access also requires an MFA-verified session (`aal2`). `super_admin` can read everything that any staff role can.

| Table | Rider | Driver | Operations | Support | Finance |
|---|---|---|---|---|---|
| `profiles` | R own | R own | R | R | — |
| `riders` | R own | — | R | R | — |
| `drivers` | — | R own | R | R | R |
| `staff` | — | — | R own | R own | R own |
| `vehicles` | — | R own | R | R | — |
| `driver_documents` | — | R own | R | — | — |
| `trusted_contacts` | R own | R own | — | — | — |
| `saved_places` | R own | — | — | — | — |
| `devices` | R own | R own | — | — | — |
| `consents` | R own | R own | — | R | — |
| `deletion_requests` | R own | R own | — | R | — |
| `service_areas` | — | — | R | R | R |
| `districts` | — | — | R | R | R |
| `pricing_rules` | — | — | R | R | R |
| `app_settings` | — | — | R | R | R |
| `promo_codes` | — | — | — | R | R |
| `fare_quotes` | R own | — | — | R | — |
| `trips` | R own | R own | R | R | R |
| `trip_events` | R own | R own | R | R | — |
| `trip_offers` | — | R own | R | R | — |
| `driver_presence` | — | R own | R | — | — |
| `trip_locations` | — | — | R | R disputed | — |
| `idempotency_keys` | — | — | — | — | — |
| `login_codes` | — | — | — | — | — |
| `payments` | R own | R own | — | R | R |
| `driver_ledger_entries` | — | R own | — | R | R |
| `driver_balances` | — | R own | — | R | R |
| `settlements` | — | R own | — | — | R |
| `promo_redemptions` | R own | — | — | R | R |
| `chat_messages` | R own | R own | — | R disputed | — |
| `ratings` | R given | R given | R | R | — |
| `sos_incidents` | R own | R own | R | R | — |
| `trip_shares` | R own | R own | — | — | — |
| `disputes` | R own | R own | R | R | R |
| `notification_outbox` | — | — | — | — | — |
| `rate_limits` | — | — | — | — | — |
| `audit_log` | — | — | — | — | — |

- Only `super_admin` reads `audit_log` and manages `staff`.
- The rider and driver on a trip see each other through `get_active_trip`, which returns only first name, photo, rating, and vehicle and plate. It never returns a phone number or full profile.
- Drivers can read their past trips, but rider identity and exact places are hidden after the trip ends. Functions do the hiding: the policy on `trips` covers whole rows, which no client can reach.
- `anon` can't read any table. The only function it can call is `redeem_login_code`.
- `super_admin` can't read `login_codes`. Nobody can.
- Operations, support and super admin can suspend and restore riders and drivers. Every such change needs a reason and is written to `audit_log`.
- Functions decide who can make each change. Only finance and super admin can change pricing, promos and settlements; only operations and super admin can approve drivers.

## 6. Storage

Private buckets are `driver-documents` and `profile-photos`. Files are stored as `{user_id}/{uuid}`. Only JPEG is allowed, up to 10 MB: the app turns every photo into one, and a PDF could carry scripts to a staff browser. There are no policies on `storage.objects`, so clients can't list, read, add or replace a file. The `document-url` function signs an upload link for one new path, which lasts 2 hours and can't overwrite, or a view link for staff, which lasts 60 seconds.

## 7. Scheduled jobs

| Job | Frequency |
|---|---|
| Expire offers, send the next batch and end searches that ran out (`match-trips`, built in Phase 4) | 5 s |
| Delete the job history of `pg_cron` after 2 days (`clean-job-history`, built in Phase 4) | Daily |
| Send the notification outbox | 5 s |
| Set unseen drivers offline; flag lost drivers on trips | 1 min |
| Check that balances equal their ledgers | Hourly |
| Document expiry reminders (30, 7 and 1 days), from Phase 7. Expiry itself needs no job | Daily |
| Retention and account deletion | Daily |

## 8. Retention

| Data | Kept for |
|---|---|
| `trip_locations` | 30 days, or until a dispute closes. **Subject to the legal check below** |
| `fare_quotes` | 30 days. `trips.quote_id` then becomes null; the trip keeps its own fare figures |
| Exact pickup and destination on `trips`, and their addresses | 30 days, then reduced to the district, or the service area without one |
| `chat_messages` | 90 days, or until a dispute closes |
| `driver_presence` | Location cleared when the driver goes offline |
| `idempotency_keys`, `rate_limits` | 24 hours |
| `login_codes` | 1 hour, removed when the next code is requested |
| `notification_outbox` | 7 days after sending |
| `trips` summary, payments, ledger, `audit_log` | To be set by legal and tax advice |

Nothing deletes old quotes yet: the retention job arrives in Phase 9. Saved places stay until the rider deletes them or the account. Older trips in history show 4B's own area names, because their exact places are gone. Geoapify allows its results to be stored, so these limits are for privacy and not for its terms.

Periods are settings, not fixed code, because a possible 180-day legal requirement could override them. See [SECURITY.md](SECURITY.md#7-privacy-and-retention).

## 9. Migrations

- Files are created with `supabase migration new` and never edited after merging.
- CI builds the database from zero, runs the tests and the Supabase advisors, then checks that generated types match. The generated types are in `apps/admin/src/lib/database.types.ts`; run `pnpm db:types` after a change.
- Nothing is created inside the `realtime` schema, which Supabase has locked. Only policies on `realtime.messages` are allowed.
- Sample data lives in `supabase/seed` and never runs in production. `pnpm db:reset` loads it, and loading it twice changes nothing.

## 10. Sources

- [Securing your API](https://supabase.com/docs/guides/api/securing-your-api), [Realtime schema restrictions](https://supabase.com/changelog/realtime-schema-locked-down-against-modification)
- [Geoapify pricing details](https://www.geoapify.com/pricing-details), which cover storing results
