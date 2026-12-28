-- Phase 4: trips, offers, matching, idempotency and cancellation.
--
-- Every change to a trip or its offers happens while the trip's row is locked, and the
-- lock order is always trip, then driver. Only private.move_trip changes a status.

create extension if not exists pg_cron with schema pg_catalog;

insert into app.app_settings (key, value) values
  ('offer_seconds', '15'),
  ('offer_batch_size', '4'),
  ('search_seconds', '180'),
  -- One radius for each round. Later rounds use the last one.
  ('search_radius_m', '[2000, 4000, 6000]'),
  ('driver_seen_seconds', '60'),
  ('free_waiting_seconds', '300'),
  -- Waiting after this much paid time is not charged.
  ('max_paid_waiting_seconds', '600'),
  ('no_show_seconds', '600'),
  ('arrive_within_m', '300'),
  ('complete_within_m', '500'),
  ('driver_cancel_limit', '3'),
  ('rider_cancel_limit', '5'),
  ('rider_cancel_window_hours', '24'),
  ('rider_block_minutes', '120');

-- Tables ----------------------------------------------------------------------

create table app.trips (
  id uuid primary key default gen_random_uuid(),
  rider_id uuid not null references app.riders (user_id) on delete restrict,
  driver_id uuid references app.drivers (user_id) on delete restrict,
  vehicle_id uuid references app.vehicles (id) on delete restrict,
  -- Quotes are deleted after 30 days. The trip keeps its own figures.
  quote_id uuid references app.fare_quotes (id) on delete set null,
  vehicle_type text not null check (vehicle_type in ('economy', 'comfort', 'motorbike')),
  status text not null default 'searching' check (status in (
    'searching', 'accepted', 'arrived', 'in_progress', 'completed', 'cancelled', 'no_drivers_found')),
  assignment_no int not null default 0,
  redispatch_count int not null default 0,
  search_round int not null default 0,
  pickup extensions.geography(Point, 4326) not null,
  destination extensions.geography(Point, 4326) not null,
  pickup_area_id uuid not null references app.service_areas (id) on delete restrict,
  destination_area_id uuid not null references app.service_areas (id) on delete restrict,
  distance_m int not null check (distance_m > 0),
  duration_s int not null check (duration_s > 0),
  fare numeric(12, 2) not null check (fare >= 0),
  waiting_per_min numeric(12, 2) not null check (waiting_per_min >= 0),
  waiting_fee numeric(12, 2) not null default 0 check (waiting_fee >= 0),
  discount numeric(12, 2) not null default 0 check (discount between 0 and fare),
  commission_rate numeric(5, 4) not null check (commission_rate between 0 and 1),
  commission numeric(12, 2) check (commission >= 0),
  total_due numeric(12, 2) not null generated always as (fare + waiting_fee - discount) stored,
  requested_at timestamptz not null default now(),
  -- When the current search began. A driver who cancels starts another one.
  searching_since timestamptz not null default now(),
  accepted_at timestamptz,
  arrived_at timestamptz,
  started_at timestamptz,
  completed_at timestamptz,
  cancelled_at timestamptz,
  no_drivers_at timestamptz,
  cancelled_by text check (cancelled_by in ('rider', 'driver', 'admin')),
  cancel_reason text check (char_length(cancel_reason) <= 500),
  -- What staff should look at: 'arrived_far', 'completed_far'.
  flags text[] not null default '{}',
  check ((driver_id is null) = (vehicle_id is null)),
  check (case
    when status in ('accepted', 'arrived', 'in_progress', 'completed') then driver_id is not null
    when status in ('searching', 'no_drivers_found') then driver_id is null
    else true end),
  check ((status = 'completed') = (commission is not null)),
  check ((status = 'cancelled') = (cancelled_by is not null) and (status = 'cancelled') = (cancelled_at is not null))
);
create unique index trips_one_active_per_rider on app.trips (rider_id)
  where status in ('searching', 'accepted', 'arrived', 'in_progress');
create unique index trips_one_active_per_driver on app.trips (driver_id)
  where status in ('accepted', 'arrived', 'in_progress');
create unique index trips_quote_id_idx on app.trips (quote_id);
create index trips_rider_id_idx on app.trips (rider_id, requested_at desc);
create index trips_driver_id_idx on app.trips (driver_id, requested_at desc);
create index trips_vehicle_id_idx on app.trips (vehicle_id);
create index trips_pickup_area_id_idx on app.trips (pickup_area_id);
create index trips_destination_area_id_idx on app.trips (destination_area_id);
create index trips_searching_idx on app.trips (searching_since) where status = 'searching';

create table app.trip_events (
  id bigint generated always as identity primary key,
  trip_id uuid not null references app.trips (id) on delete restrict,
  from_status text,
  to_status text not null,
  -- Null for the system.
  actor_id uuid references auth.users (id) on delete restrict,
  actor_role text not null check (actor_role in ('rider', 'driver', 'admin', 'system')),
  reason text,
  created_at timestamptz not null default now()
);
create index trip_events_trip_id_idx on app.trip_events (trip_id, id);
create index trip_events_actor_id_idx on app.trip_events (actor_id);
create trigger append_only before update or delete on app.trip_events
  for each row execute function private.reject_change();
create trigger append_only_truncate before truncate on app.trip_events
  for each statement execute function private.reject_change();

create table app.trip_offers (
  id uuid primary key default gen_random_uuid(),
  trip_id uuid not null references app.trips (id) on delete cascade,
  driver_id uuid not null references app.drivers (user_id) on delete restrict,
  round int not null,
  status text not null default 'pending'
    check (status in ('pending', 'accepted', 'rejected', 'expired', 'superseded')),
  pickup_distance_m int not null check (pickup_distance_m >= 0),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null
);
create unique index offers_one_pending_per_driver on app.trip_offers (driver_id) where status = 'pending';
-- Asked once, except a driver who lost the race and never refused. The index above still
-- allows only one live offer.
create unique index offers_once_per_trip on app.trip_offers (trip_id, driver_id) where status <> 'superseded';
create index trip_offers_trip_id_idx on app.trip_offers (trip_id);
create index trip_offers_driver_id_idx on app.trip_offers (driver_id, created_at desc);

-- Where each driver is now. Phase 5 adds the functions that write it.
create table app.driver_presence (
  driver_id uuid primary key references app.drivers (user_id) on delete cascade,
  is_online boolean not null default false,
  location extensions.geography(Point, 4326),
  heading smallint check (heading between 0 and 359),
  accuracy_m int check (accuracy_m >= 0),
  seen_at timestamptz not null default now()
);
create index driver_presence_location_idx on app.driver_presence using gist (location) where is_online;

create table app.idempotency_keys (
  user_id uuid not null references auth.users (id) on delete cascade,
  operation text not null,
  key uuid not null,
  request_hash bytea not null,
  response jsonb,
  expires_at timestamptz not null,
  primary key (user_id, operation, key)
);

-- RLS -------------------------------------------------------------------------

alter table app.trips enable row level security;
alter table app.trip_events enable row level security;
alter table app.trip_offers enable row level security;
alter table app.driver_presence enable row level security;
alter table app.idempotency_keys enable row level security;

create policy read on app.trips for select to authenticated
  using (rider_id = (select private.current_user_id()) or driver_id = (select private.current_user_id())
    or (select private.staff_role()) is not null);
create policy read on app.trip_events for select to authenticated
  using (exists (select from app.trips t where t.id = trip_id
      and (select private.current_user_id()) in (t.rider_id, t.driver_id))
    or (select private.staff_role()) in ('operations', 'support', 'super_admin'));
create policy read on app.trip_offers for select to authenticated
  using (driver_id = (select private.current_user_id())
    or (select private.staff_role()) in ('operations', 'support', 'super_admin'));
create policy read on app.driver_presence for select to authenticated
  using (driver_id = (select private.current_user_id())
    or (select private.staff_role()) in ('operations', 'super_admin'));
-- idempotency_keys has no grant. The policy states that nobody reads it.
create policy nobody on app.idempotency_keys for select to authenticated using (false);
grant select on app.trips, app.trip_events, app.trip_offers, app.driver_presence to authenticated;

-- The state machine -----------------------------------------------------------

-- docs/ARCHITECTURE.md section 4. Without a role, says whether anyone may make the move.
create function private.may_move(p_from text, p_to text, p_role text default null) returns boolean
language sql immutable set search_path = '' as $$
  select exists (select from (values
    ('searching', 'accepted', 'driver'),
    ('searching', 'no_drivers_found', 'system'),
    ('searching', 'cancelled', 'rider'),
    ('searching', 'cancelled', 'admin'),
    ('accepted', 'arrived', 'driver'),
    ('accepted', 'searching', 'driver'),
    ('accepted', 'cancelled', 'rider'),
    ('accepted', 'cancelled', 'admin'),
    ('arrived', 'in_progress', 'driver'),
    ('arrived', 'searching', 'driver'),
    ('arrived', 'cancelled', 'rider'),
    ('arrived', 'cancelled', 'admin'),
    ('arrived', 'cancelled', 'driver'), -- a no-show
    ('in_progress', 'completed', 'driver'),
    ('in_progress', 'completed', 'admin'),
    ('in_progress', 'cancelled', 'admin')
  ) m (from_status, to_status, role)
  where m.from_status = p_from and m.to_status = p_to and (p_role is null or m.role = p_role))
$$;

-- The second safeguard, which holds even for a privileged function.
create function private.protect_trip() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    if new.status <> 'searching' then
      raise exception 'invalid_transition';
    end if;
    return new;
  end if;
  if new.status <> old.status and not private.may_move(old.status, new.status)
    or new.status = old.status and (new.driver_id, new.vehicle_id) is distinct from (old.driver_id, old.vehicle_id)
    or new.rider_id <> old.rider_id then
    raise exception 'invalid_transition';
  end if;
  if old.status in ('completed', 'cancelled', 'no_drivers_found')
    and (new.fare, new.waiting_fee, new.discount, new.commission_rate, new.commission)
      is distinct from (old.fare, old.waiting_fee, old.discount, old.commission_rate, old.commission) then
    raise exception 'trip_fixed';
  end if;
  return new;
end
$$;
create trigger state_machine before insert or update on app.trips
  for each row execute function private.protect_trip();

-- The only place that changes a status. The caller has locked the trip.
create function private.move_trip(
  p_trip app.trips, p_to text, p_role text, p_reason text, p_driver uuid default null, p_vehicle uuid default null
) returns app.trips
language plpgsql security definer set search_path = '' as $$
declare
  moved app.trips;
begin
  if not private.may_move(p_trip.status, p_to, p_role) then
    -- An exception undoes every write, so the attempt goes to the server's log.
    raise log 'invalid_transition trip=% from=% to=% role=%', p_trip.id, p_trip.status, p_to, p_role;
    raise exception 'invalid_transition';
  end if;
  update app.trips t set
    status = p_to,
    driver_id = case p_to when 'accepted' then p_driver when 'searching' then null else t.driver_id end,
    vehicle_id = case p_to when 'accepted' then p_vehicle when 'searching' then null else t.vehicle_id end,
    assignment_no = t.assignment_no + (p_to = 'accepted')::int,
    redispatch_count = t.redispatch_count + (p_to = 'searching')::int,
    search_round = case p_to when 'searching' then 0 else t.search_round end,
    searching_since = case p_to when 'searching' then now() else t.searching_since end,
    accepted_at = case p_to when 'accepted' then now() when 'searching' then null else t.accepted_at end,
    arrived_at = case p_to when 'arrived' then now() when 'searching' then null else t.arrived_at end,
    started_at = case p_to when 'in_progress' then now() else t.started_at end,
    completed_at = case p_to when 'completed' then now() else t.completed_at end,
    cancelled_at = case p_to when 'cancelled' then now() else t.cancelled_at end,
    no_drivers_at = case p_to when 'no_drivers_found' then now() else t.no_drivers_at end,
    cancelled_by = case p_to when 'cancelled' then p_role else t.cancelled_by end,
    cancel_reason = case p_to when 'cancelled' then p_reason else t.cancel_reason end,
    waiting_fee = case p_to when 'in_progress' then private.waiting_fee(
        least(floor(extract(epoch from now() - t.arrived_at))::int,
          private.setting_int('free_waiting_seconds') + private.setting_int('max_paid_waiting_seconds')),
        private.setting_int('free_waiting_seconds'),
        t.waiting_per_min) else t.waiting_fee end,
    commission = case p_to when 'completed' then (private.trip_amounts(
        t.fare, t.waiting_fee, t.discount, t.commission_rate) ->> 'commission')::numeric end
  where t.id = p_trip.id
  returning * into moved;
  if p_to <> 'searching' then
    update app.trip_offers set status = 'superseded' where trip_id = p_trip.id and status = 'pending';
  end if;
  insert into app.trip_events (trip_id, from_status, to_status, actor_id, actor_role, reason)
  values (p_trip.id, p_trip.status, p_to, case when p_role <> 'system' then auth.uid() end, p_role, p_reason);
  return moved;
end
$$;

-- Idempotency -----------------------------------------------------------------

-- Takes the key, or returns the answer that it already gave. A second request with the
-- same key waits here until the first one is finished.
create function private.claim_key(p_user uuid, p_operation text, p_key uuid, p_request jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  hash bytea := sha256(convert_to(p_request::text, 'UTF8'));
  saved app.idempotency_keys;
begin
  if p_key is null then
    raise exception 'invalid_input';
  end if;
  insert into app.idempotency_keys as k (user_id, operation, key, request_hash, expires_at)
  values (p_user, p_operation, p_key, hash, now() + interval '24 hours')
  on conflict (user_id, operation, key) do update
    set request_hash = excluded.request_hash, response = null, expires_at = excluded.expires_at
    where k.expires_at <= now();
  if found then
    return null;
  end if;
  select * into saved from app.idempotency_keys
  where user_id = p_user and operation = p_operation and key = p_key;
  if saved.request_hash <> hash then
    raise exception 'idempotency_conflict';
  end if;
  return saved.response;
end
$$;

create function private.save_answer(p_user uuid, p_operation text, p_key uuid, p_response jsonb) returns jsonb
language sql security definer set search_path = '' as $$
  update app.idempotency_keys set response = p_response
  where user_id = p_user and operation = p_operation and key = p_key
  returning response
$$;

-- Answers are kept for a day, so they hold no name, place or phone number.
create function private.trip_answer(p_trip app.trips) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object('trip_id', p_trip.id, 'status', p_trip.status, 'assignment_no', p_trip.assignment_no)
    || case when p_trip.status = 'completed'
      then private.trip_amounts(p_trip.fare, p_trip.waiting_fee, p_trip.discount, p_trip.commission_rate)
      else '{}' end
$$;

-- Who may act on a trip -------------------------------------------------------

create function private.require_driver() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  driver_status text;
begin
  select status into driver_status from app.drivers where user_id = uid;
  if driver_status is null then
    raise exception 'not_a_driver';
  elsif driver_status = 'suspended' then
    raise exception 'account_suspended';
  end if;
  return uid;
end
$$;

-- Locks the trip. One that belongs to somebody else looks like one that doesn't exist.
create function private.lock_trip(p_trip_id uuid, p_role text, p_user uuid) returns app.trips
language plpgsql security definer set search_path = '' as $$
declare
  trip app.trips;
begin
  select * into trip from app.trips where id = p_trip_id for update;
  if not found or (p_role = 'rider' and trip.rider_id <> p_user)
    or (p_role = 'driver' and trip.driver_id is distinct from p_user) then
    raise exception 'trip_not_found';
  end if;
  return trip;
end
$$;

-- The driver's approved vehicle of that type, or null if the driver can't work with it now.
create function private.usable_vehicle(p_driver uuid, p_type text) returns uuid
language sql stable security definer set search_path = '' as $$
  select v.id from app.vehicles v
  where v.driver_id = p_driver and v.type = p_type and v.status = 'approved'
    and private.driver_blockers(p_driver) = '{}'
$$;

-- Matching --------------------------------------------------------------------

-- Sends the next batch of offers, or ends the search. Does nothing while an offer is live.
create function private.dispatch_trip(p_trip_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  trip app.trips;
  search_ends timestamptz;
  this_round int;
  radii jsonb := (select value from app.app_settings where key = 'search_radius_m');
  radius_m float8;
begin
  select * into trip from app.trips where id = p_trip_id for update;
  if trip.status is distinct from 'searching' then
    return;
  end if;
  search_ends := trip.searching_since + make_interval(secs => private.setting_int('search_seconds'));
  if now() >= search_ends then
    perform private.move_trip(trip, 'no_drivers_found', 'system', null);
    return;
  end if;
  update app.trip_offers set status = 'expired'
  where trip_id = trip.id and status = 'pending' and expires_at <= now();
  if exists (select from app.trip_offers where trip_id = trip.id and status = 'pending') then
    return;
  end if;
  -- A suspended rider's search runs out without bothering anyone.
  if not exists (select from app.riders where user_id = trip.rider_id and status = 'active') then
    return;
  end if;

  update app.trips set search_round = search_round + 1 where id = trip.id returning search_round into this_round;
  radius_m := (radii ->> (least(this_round, jsonb_array_length(radii)) - 1))::float8;
  -- skip locked passes over a driver whom another trip is taking at this moment.
  insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
  select trip.id, near.user_id, this_round, near.away_m,
    least(now() + make_interval(secs => private.setting_int('offer_seconds')), search_ends)
  from (
    select d.user_id, extensions.st_distance(p.location, trip.pickup) as away_m
    from app.driver_presence p join app.drivers d on d.user_id = p.driver_id
    where p.is_online and p.seen_at > now() - make_interval(secs => private.setting_int('driver_seen_seconds'))
      and extensions.st_dwithin(p.location, trip.pickup, radius_m)
      and d.user_id <> trip.rider_id
      and not exists (select from app.trip_offers o
        where o.driver_id = d.user_id
          and (o.status = 'pending' or o.trip_id = trip.id and o.status <> 'superseded'))
      and not exists (select from app.trips t
        where t.driver_id = d.user_id and t.status in ('accepted', 'arrived', 'in_progress'))
      and private.usable_vehicle(d.user_id, trip.vehicle_type) is not null
    order by away_m, d.user_id
    limit private.setting_int('offer_batch_size')
    for update of d skip locked
  ) near
  on conflict do nothing;
end
$$;

-- Looks after one trip. One that somebody is changing right now waits for the next run,
-- and one that fails doesn't stop the others.
create function private.match_trip(p_trip_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform from app.trips where id = p_trip_id and status = 'searching' for update skip locked;
  if found then
    perform private.dispatch_trip(p_trip_id);
  end if;
exception when others then
  raise warning 'matching_failed trip=% code=%', p_trip_id, sqlstate;
end
$$;

-- The rider's side ------------------------------------------------------------

create function private.request_trip(p_quote_id uuid, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
  saved jsonb := private.claim_key(uid, 'request_trip', p_key, jsonb_build_object('quote_id', p_quote_id));
  quote app.fare_quotes;
  trip app.trips;
begin
  if saved is not null then
    return saved;
  end if;
  perform private.use_rate_limit(uid, 'trip_request', 5, interval '10 minutes');
  if exists (select from app.trips where rider_id = uid
             and status in ('searching', 'accepted', 'arrived', 'in_progress')) then
    raise exception 'trip_active';
  end if;
  quote := private.use_quote(p_quote_id);
  begin
    insert into app.trips (rider_id, quote_id, vehicle_type, pickup, destination, distance_m, duration_s,
      pickup_area_id, destination_area_id, fare, waiting_per_min, commission_rate)
    -- A quote is only given when both ends are in the area of its price.
    select uid, quote.id, quote.vehicle_type, quote.pickup, quote.destination, quote.distance_m, quote.duration_s,
      r.service_area_id, r.service_area_id, quote.fare, r.waiting_per_min, r.commission_rate
    from app.pricing_rules r where r.id = quote.pricing_rule_id
    returning * into trip;
  exception when unique_violation then
    raise exception 'trip_active';
  end;
  -- After the insert, which waits for a cancellation that is still being saved.
  if exists (select from app.riders where user_id = uid and blocked_until > now()) then
    raise exception 'rider_blocked';
  end if;
  insert into app.trip_events (trip_id, to_status, actor_id, actor_role) values (trip.id, trip.status, uid, 'rider');
  perform private.dispatch_trip(trip.id);
  return private.save_answer(uid, 'request_trip', p_key, private.trip_answer(trip));
end
$$;

create function private.cancel_trip(p_trip_id uuid, p_reason text, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
  saved jsonb := private.claim_key(uid, 'cancel_trip', p_key,
    jsonb_build_object('trip_id', p_trip_id, 'reason', p_reason));
  trip app.trips;
  blocks boolean := false;
begin
  if saved is not null then
    return saved;
  end if;
  if p_reason is null or p_reason not in ('plans_changed', 'driver_too_far', 'wrong_place') then
    raise exception 'invalid_input';
  end if;
  trip := private.move_trip(private.lock_trip(p_trip_id, 'rider', uid), 'cancelled', 'rider', p_reason);
  if trip.accepted_at is not null then
    blocks := (select count(*) from app.trips
      where rider_id = uid and status = 'cancelled' and cancelled_by = 'rider' and accepted_at is not null
        and cancelled_at > now() - make_interval(hours => private.setting_int('rider_cancel_window_hours')))
      >= private.setting_int('rider_cancel_limit');
    if blocks then
      update app.riders
      set blocked_until = now() + make_interval(mins => private.setting_int('rider_block_minutes'))
      where user_id = uid;
    end if;
  end if;
  return private.save_answer(uid, 'cancel_trip', p_key,
    private.trip_answer(trip) || jsonb_build_object('blocked', blocks));
end
$$;

-- The driver's side -----------------------------------------------------------

-- Losing is an ordinary result: trip_taken, trip_ended or offer_expired.
create function private.accept_offer(p_offer_id uuid, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_driver();
  saved jsonb := private.claim_key(uid, 'accept_offer', p_key, jsonb_build_object('offer_id', p_offer_id));
  offer app.trip_offers;
  trip app.trips;
  vehicle uuid;
  result text;
begin
  if saved is not null then
    return saved;
  end if;
  select * into offer from app.trip_offers where id = p_offer_id and driver_id = uid;
  if not found then
    raise exception 'offer_not_found';
  end if;
  select * into trip from app.trips where id = offer.trip_id for update;
  -- Read again, because the lock may have waited for another driver.
  select * into offer from app.trip_offers where id = p_offer_id;

  result := case
    when offer.status = 'accepted' then case
      when trip.driver_id = uid and trip.status in ('accepted', 'arrived', 'in_progress') then 'accepted'
      -- It ended since, or this driver cancelled it.
      else 'trip_ended' end
    when trip.status in ('cancelled', 'no_drivers_found') then 'trip_ended'
    when offer.status = 'superseded' then 'trip_taken'
    -- The real time and not the start of this request, which may have waited.
    when offer.status <> 'pending' or offer.expires_at <= clock_timestamp() then 'offer_expired'
    when not exists (select from app.riders where user_id = trip.rider_id and status = 'active') then 'trip_ended'
  end;
  if result is null then
    perform from app.drivers where user_id = uid for update;
    if exists (select from app.trips where driver_id = uid and status in ('accepted', 'arrived', 'in_progress')) then
      raise exception 'driver_busy';
    end if;
    vehicle := private.usable_vehicle(uid, trip.vehicle_type);
    if vehicle is null or not exists (select from app.driver_presence where driver_id = uid and is_online) then
      raise exception 'not_eligible';
    end if;
    update app.trip_offers set status = 'accepted' where id = offer.id;
    trip := private.move_trip(trip, 'accepted', 'driver', null, uid, vehicle);
    result := 'accepted';
  end if;
  return private.save_answer(uid, 'accept_offer', p_key, jsonb_build_object('result', result)
    || case when result = 'accepted' then private.trip_answer(trip) else '{}' end);
end
$$;

-- Rejecting twice changes nothing, so it needs no key.
create function private.reject_offer(p_offer_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_driver();
  trip uuid := (select trip_id from app.trip_offers where id = p_offer_id and driver_id = uid);
  result text;
begin
  if trip is null then
    raise exception 'offer_not_found';
  end if;
  perform from app.trips where id = trip for update;
  update app.trip_offers set status = 'rejected' where id = p_offer_id and status = 'pending';
  if found then
    -- Asks the next drivers at once if this was the last one.
    perform private.dispatch_trip(trip);
  end if;
  select status into result from app.trip_offers where id = p_offer_id;
  return jsonb_build_object('result', result);
end
$$;

-- A driver whose last position isn't near the place needs a reason, and staff see a flag.
-- Poor GPS must never trap a driver. Returns the reason to write down, if it mattered.
create function private.check_near(
  p_trip app.trips, p_place extensions.geography, p_limit text, p_reason text, p_error text, p_flag text
) returns text
language plpgsql security definer set search_path = '' as $$
begin
  if p_reason not in ('gps_wrong', 'road_closed', 'rider_request') then
    raise exception 'invalid_input';
  end if;
  if exists (select from app.driver_presence p where p.driver_id = p_trip.driver_id
      and p.seen_at > now() - make_interval(secs => private.setting_int('driver_seen_seconds'))
      and extensions.st_dwithin(p.location, p_place, private.setting_int(p_limit))) then
    return null;
  end if;
  if p_reason is null then
    raise exception '%', p_error;
  end if;
  update app.trips set flags = array_append(array_remove(flags, p_flag), p_flag) where id = p_trip.id;
  return p_reason;
end
$$;

create function private.mark_arrived(p_trip_id uuid, p_far_reason text, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_driver();
  saved jsonb := private.claim_key(uid, 'mark_arrived', p_key,
    jsonb_build_object('trip_id', p_trip_id, 'far_reason', p_far_reason));
  trip app.trips;
  reason text;
begin
  if saved is not null then
    return saved;
  end if;
  trip := private.lock_trip(p_trip_id, 'driver', uid);
  if trip.status = 'accepted' then
    reason := private.check_near(trip, trip.pickup, 'arrive_within_m', p_far_reason, 'far_from_pickup', 'arrived_far');
  end if;
  trip := private.move_trip(trip, 'arrived', 'driver', reason);
  return private.save_answer(uid, 'mark_arrived', p_key, private.trip_answer(trip));
end
$$;

create function private.start_trip(p_trip_id uuid, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_driver();
  saved jsonb := private.claim_key(uid, 'start_trip', p_key, jsonb_build_object('trip_id', p_trip_id));
begin
  if saved is not null then
    return saved;
  end if;
  return private.save_answer(uid, 'start_trip', p_key, private.trip_answer(
    private.move_trip(private.lock_trip(p_trip_id, 'driver', uid), 'in_progress', 'driver', null)));
end
$$;

create function private.complete_trip(p_trip_id uuid, p_far_reason text, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_driver();
  saved jsonb := private.claim_key(uid, 'complete_trip', p_key,
    jsonb_build_object('trip_id', p_trip_id, 'far_reason', p_far_reason));
  trip app.trips;
  reason text;
begin
  if saved is not null then
    return saved;
  end if;
  trip := private.lock_trip(p_trip_id, 'driver', uid);
  if trip.status = 'in_progress' then
    reason := private.check_near(trip, trip.destination, 'complete_within_m', p_far_reason,
      'far_from_destination', 'completed_far');
  end if;
  trip := private.move_trip(trip, 'completed', 'driver', reason);
  return private.save_answer(uid, 'complete_trip', p_key, private.trip_answer(trip));
end
$$;

-- The trip searches again, unless the rider never came or too many drivers cancelled.
create function private.driver_cancel_trip(p_trip_id uuid, p_reason text, p_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_driver();
  saved jsonb := private.claim_key(uid, 'driver_cancel_trip', p_key,
    jsonb_build_object('trip_id', p_trip_id, 'reason', p_reason));
  trip app.trips;
begin
  if saved is not null then
    return saved;
  end if;
  if p_reason is null
    or p_reason not in ('vehicle_problem', 'pickup_too_far', 'pickup_unreachable', 'rider_no_show') then
    raise exception 'invalid_input';
  end if;
  trip := private.lock_trip(p_trip_id, 'driver', uid);
  if p_reason = 'rider_no_show' then
    if trip.status = 'arrived'
      and trip.arrived_at > now() - make_interval(secs => private.setting_int('no_show_seconds')) then
      raise exception 'too_early';
    end if;
    trip := private.move_trip(trip, 'cancelled', 'driver', p_reason);
  else
    trip := private.move_trip(trip, 'searching', 'driver', p_reason);
    if trip.redispatch_count >= private.setting_int('driver_cancel_limit') then
      trip := private.move_trip(trip, 'no_drivers_found', 'system', null);
    else
      perform private.dispatch_trip(trip.id);
    end if;
  end if;
  return private.save_answer(uid, 'driver_cancel_trip', p_key, private.trip_answer(trip));
end
$$;

-- What the apps show ----------------------------------------------------------

create function private.first_name(p_user uuid) returns text
language sql stable security definer set search_path = '' as $$
  select split_part(display_name, ' ', 1) from app.profiles where id = p_user
$$;

create function private.point_json(p extensions.geography) returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object('lat', extensions.st_y(p::extensions.geometry), 'lon', extensions.st_x(p::extensions.geometry))
$$;

-- The caller's trip in one of the two apps, or null. The two people on a trip see each
-- other only here: a first name, a rating and the car, and only until the trip ends.
create function private.get_active_trip(p_app text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid;
  t app.trips;
  shown jsonb;
begin
  if p_app = 'rider' then
    uid := private.require_rider(private.require_user());
    select * into t from app.trips where rider_id = uid
      and status in ('searching', 'accepted', 'arrived', 'in_progress');
  elsif p_app = 'driver' then
    uid := private.require_driver();
    select * into t from app.trips where driver_id = uid and status in ('accepted', 'arrived', 'in_progress');
  else
    raise exception 'invalid_input';
  end if;

  if t.id is not null then
    shown := jsonb_build_object('id', t.id, 'status', t.status, 'assignment_no', t.assignment_no,
      'redispatch_count', t.redispatch_count, 'vehicle_type', t.vehicle_type, 'distance_m', t.distance_m,
      'pickup', private.point_json(t.pickup), 'destination', private.point_json(t.destination),
      'fare', t.fare::text, 'waiting_fee', t.waiting_fee::text, 'discount', t.discount::text,
      'total_due', t.total_due::text, 'accepted_at', t.accepted_at, 'arrived_at', t.arrived_at);
    if p_app = 'rider' then
      shown := shown || jsonb_build_object(
        'search_seconds_left', case when t.status = 'searching' then greatest(0, private.setting_int('search_seconds')
          - floor(extract(epoch from now() - t.searching_since))::int) end,
        'driver', (select jsonb_build_object('name', private.first_name(d.user_id), 'rating', d.rating_avg::text,
            'vehicle', jsonb_build_object('make_model', v.make_model, 'colour', v.colour, 'plate', v.plate))
          from app.drivers d join app.vehicles v on v.id = t.vehicle_id where d.user_id = t.driver_id));
    else
      shown := shown || jsonb_build_object('commission_rate', t.commission_rate::text,
        'driver_net', private.trip_amounts(t.fare, t.waiting_fee, t.discount, t.commission_rate) ->> 'driver_net',
        'rider', (select jsonb_build_object('name', private.first_name(r.user_id), 'rating', r.rating_avg::text)
          from app.riders r where r.user_id = t.rider_id));
    end if;
  end if;
  if p_app = 'rider' then
    return jsonb_build_object('trip', shown);
  end if;
  return jsonb_build_object('trip', shown, 'offer', (
    select jsonb_build_object('id', o.id, 'vehicle_type', ot.vehicle_type,
      'pickup_distance_m', o.pickup_distance_m, 'distance_m', ot.distance_m,
      'destination_area', jsonb_build_object('ar', a.name_ar, 'en', a.name_en),
      'fare', ot.fare::text, 'commission_rate', ot.commission_rate::text,
      'driver_net', private.trip_amounts(ot.fare, 0, ot.discount, ot.commission_rate) ->> 'driver_net',
      'seconds_left', floor(extract(epoch from o.expires_at - now()))::int)
    from app.trip_offers o join app.trips ot on ot.id = o.trip_id
      join app.service_areas a on a.id = ot.destination_area_id
    where o.driver_id = uid and o.status = 'pending' and o.expires_at > now()));
end
$$;

-- Staff -----------------------------------------------------------------------

create function private.admin_end_trip(p_trip_id uuid, p_to text, p_action text, p_reason text, p_key uuid)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations');
  reason text := private.require_reason(p_reason);
  saved jsonb := private.claim_key(auth.uid(), p_action, p_key,
    jsonb_build_object('trip_id', p_trip_id, 'reason', reason));
  old_trip app.trips;
  trip app.trips;
begin
  if saved is not null then
    return saved;
  end if;
  old_trip := private.lock_trip(p_trip_id, 'admin', auth.uid());
  trip := private.move_trip(old_trip, p_to, 'admin', reason);
  perform private.write_audit(staff_role, p_action, 'trip', trip.id,
    jsonb_build_object('status', old_trip.status), jsonb_build_object('status', trip.status), reason);
  return private.save_answer(auth.uid(), p_action, p_key, private.trip_answer(trip));
end
$$;

create function private.admin_cancel_trip(p_trip_id uuid, p_reason text, p_key uuid) returns jsonb
language sql security definer set search_path = '' as $$
  select private.admin_end_trip(p_trip_id, 'cancelled', 'trip.cancel', p_reason, p_key)
$$;

create function private.admin_complete_trip(p_trip_id uuid, p_reason text, p_key uuid) returns jsonb
language sql security definer set search_path = '' as $$
  select private.admin_end_trip(p_trip_id, 'completed', 'trip.complete', p_reason, p_key)
$$;

-- The exposed functions -------------------------------------------------------

create function api.request_trip(quote_id uuid, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.request_trip(quote_id, idempotency_key);

create function api.cancel_trip(trip_id uuid, reason text, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.cancel_trip(trip_id, reason, idempotency_key);

create function api.accept_offer(offer_id uuid, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.accept_offer(offer_id, idempotency_key);

create function api.reject_offer(offer_id uuid) returns jsonb
language sql security invoker set search_path = ''
return private.reject_offer(offer_id);

create function api.mark_arrived(trip_id uuid, far_reason text, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.mark_arrived(trip_id, far_reason, idempotency_key);

create function api.start_trip(trip_id uuid, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.start_trip(trip_id, idempotency_key);

create function api.complete_trip(trip_id uuid, far_reason text, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.complete_trip(trip_id, far_reason, idempotency_key);

create function api.driver_cancel_trip(trip_id uuid, reason text, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.driver_cancel_trip(trip_id, reason, idempotency_key);

create function api.get_active_trip(app text) returns jsonb
language sql stable security invoker set search_path = ''
return private.get_active_trip(app);

create function api.admin_cancel_trip(trip_id uuid, reason text, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.admin_cancel_trip(trip_id, reason, idempotency_key);

create function api.admin_complete_trip(trip_id uuid, reason text, idempotency_key uuid) returns jsonb
language sql security invoker set search_path = ''
return private.admin_complete_trip(trip_id, reason, idempotency_key);

grant execute on function
  api.request_trip(uuid, uuid), private.request_trip(uuid, uuid),
  api.cancel_trip(uuid, text, uuid), private.cancel_trip(uuid, text, uuid),
  api.accept_offer(uuid, uuid), private.accept_offer(uuid, uuid),
  api.reject_offer(uuid), private.reject_offer(uuid),
  api.mark_arrived(uuid, text, uuid), private.mark_arrived(uuid, text, uuid),
  api.start_trip(uuid, uuid), private.start_trip(uuid, uuid),
  api.complete_trip(uuid, text, uuid), private.complete_trip(uuid, text, uuid),
  api.driver_cancel_trip(uuid, text, uuid), private.driver_cancel_trip(uuid, text, uuid),
  api.get_active_trip(text), private.get_active_trip(text),
  api.admin_cancel_trip(uuid, text, uuid), private.admin_cancel_trip(uuid, text, uuid),
  api.admin_complete_trip(uuid, text, uuid), private.admin_complete_trip(uuid, text, uuid)
  to authenticated;

-- Jobs ------------------------------------------------------------------------

-- Commits after each trip, so nobody waits for the whole run. The loop is here because a
-- function can't commit, and a procedure that commits can't fix its search_path.
select cron.schedule('match-trips', '5 seconds', $job$
do $$
declare
  next_trip uuid;
begin
  for next_trip in select id from app.trips where status = 'searching' order by searching_since loop
    perform private.match_trip(next_trip);
    commit;
  end loop;
end
$$
$job$);
-- pg_cron writes a row for every run and never deletes one.
select cron.schedule('clean-job-history', '17 3 * * *',
  $$delete from cron.job_run_details where start_time < now() - interval '2 days'$$);
