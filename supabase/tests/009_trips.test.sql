-- T-STATE-1, T-IDEM-1, T-IDEM-3, T-MATCH-1 to T-MATCH-4 and RID-5: trips, offers and matching.
-- Races need several connections, so they are in tests/trip_races.test.mjs.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

-- 1 operations, 2 support, 3 super admin, 5 and 6 riders, 7 suspended rider, 10 to 29 drivers.
create temp table people as
  select n, ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid as id
  from unnest(array[1, 2, 3, 5, 6, 7] || array(select generate_series(10, 29))) n;
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;
insert into auth.users (id, phone, email)
select id, case when n > 4 then '201000000' || lpad(n::text, 3, '0') end,
       case when n <= 4 then n || '@example.test' end from people;
insert into auth.sessions (id, user_id) select id, id from people;
insert into app.staff (user_id, role) values
  (pg_temp.id(1), 'operations'), (pg_temp.id(2), 'support'), (pg_temp.id(3), 'super_admin');
insert into app.profiles (id, display_name, locale)
select id, 'Person' || n || ' Lastname', 'en' from people where n > 4;
insert into app.riders (user_id, status)
select id, case n when 7 then 'suspended' else 'active' end from people where n between 5 and 7;

create function pg_temp.add_driver(n int, vehicle text default 'economy') returns void language sql as $$
  insert into app.drivers (user_id, status, approved_at) values (pg_temp.id(n), 'approved', now());
  insert into app.vehicles (id, driver_id, type, make_model, year, colour, plate, status)
  values (pg_temp.id(n), pg_temp.id(n), vehicle, 'Test car', 2020, 'White', 'test ' || n, 'approved');
  insert into app.driver_documents (driver_id, vehicle_id, kind, storage_path, back_storage_path, issued_on, expires_on, status)
  select pg_temp.id(n), case when k = 'vehicle_licence' then pg_temp.id(n) end, k, n || '/' || k,
    case when k in ('national_id', 'driving_licence', 'vehicle_licence') then n || '/back/' || k end,
    case when k = 'criminal_record' then private.today() end,
    case when k <> 'photo' then private.today() + 60 end, 'approved'
  from unnest(array['national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo']) k;
$$;
select pg_temp.add_driver(n) from generate_series(10, 29) n;

-- Runs one expression as that person and keeps its effects. Returns the result, or the error.
create function pg_temp.run(n int, expression text) returns text language plpgsql as $$
declare
  result text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id(n),
    'role', 'authenticated', 'aal', 'aal2', 'session_id', pg_temp.id(n))::text, true);
  perform set_config('role', 'authenticated', true);
  begin
    execute 'select ' || expression into result;
  exception when others then
    result := sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  return coalesce(result, 'ok');
end
$$;

-- The test has its own area, prices and settings, whatever is loaded.
insert into app.service_areas (id, name_ar, name_en, boundary, active) values
  ('00000000-0000-4000-a000-000000000001', 'مربع', 'Square',
   'SRID=4326;MULTIPOLYGON(((11 10, 12 10, 12 11, 11 11, 11 10)))', true);
insert into app.pricing_rules
  (id, service_area_id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min, commission_rate, effective_from)
values ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-a000-000000000001',
  'economy', 15, 5, 0.75, 30, 1, 0.1, now() - interval '1 day');

-- The pickup is at 10.5, 11.5. One thousandth of a degree north is about 110.6 m.
create function pg_temp.quote(n int, vehicle text default 'economy') returns uuid language sql as $$
  insert into app.fare_quotes (rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare,
    pricing_rule_id, expires_at)
  values (pg_temp.id(n), vehicle, 'SRID=4326;POINT(11.5 10.5)', 'SRID=4326;POINT(11.55 10.55)', 9000, 1200, 85,
    '00000000-0000-4000-b000-000000000001', now() + interval '5 minutes')
  returning id
$$;
create function pg_temp.place(n int, metres numeric, online boolean default true, seen interval default '0')
returns void language sql as $$
  insert into app.driver_presence (driver_id, is_online, location, seen_at)
  values (pg_temp.id(n), online, extensions.st_setsrid(extensions.st_makepoint(11.5, 10.5 + metres / 110600), 4326),
    now() - seen)
  on conflict (driver_id) do update set is_online = excluded.is_online, location = excluded.location,
    seen_at = excluded.seen_at
$$;
create function pg_temp.request(n int, quote uuid, key uuid default gen_random_uuid()) returns text
language sql as $$
  select pg_temp.run(n, format('api.request_trip(%L, null, null, %L)', quote, key))
$$;
create function pg_temp.offered(trip uuid) returns text language sql as $$
  select coalesce(string_agg(right(driver_id::text, 2) || ':' || status, ' ' order by round, pickup_distance_m), '')
  from app.trip_offers where trip_id = trip
$$;
create function pg_temp.status(trip uuid) returns text language sql as $$
  select status from app.trips where id = trip
$$;
create function pg_temp.offer(trip uuid, n int) returns uuid language sql as $$
  select id from app.trip_offers where trip_id = trip and driver_id = pg_temp.id(n)
  order by status = 'pending' desc limit 1
$$;
create function pg_temp.accept(trip uuid, n int, key uuid default gen_random_uuid()) returns text language sql as $$
  select pg_temp.run(n, format('api.accept_offer(%L, %L)', pg_temp.offer(trip, n), key))
$$;
-- Moves the clock forward for one trip, by moving its times back.
create function pg_temp.pass(trip uuid, seconds int) returns void language sql as $$
  update app.trips set searching_since = searching_since - make_interval(secs => seconds),
    arrived_at = arrived_at - make_interval(secs => seconds) where id = trip;
  update app.trip_offers set expires_at = expires_at - make_interval(secs => seconds) where trip_id = trip;
$$;
-- Puts a trip in a status without the api, along the allowed path.
create function pg_temp.trip_in(target text, rider int default 5, driver int default 10) returns uuid
language plpgsql as $$
declare
  t app.trips;
  step text;
  new_quote uuid := pg_temp.quote(rider);
begin
  insert into app.trips (rider_id, quote_id, vehicle_type, pickup, destination, distance_m, duration_s,
    pickup_area_id, destination_area_id, fare, waiting_per_min, commission_rate)
  select q.rider_id, q.id, q.vehicle_type, q.pickup, q.destination, q.distance_m, q.duration_s,
    '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001', q.fare, 1, 0.1
  from app.fare_quotes q where q.id = new_quote returning * into t;
  foreach step in array case target
    when 'searching' then '{}' when 'no_drivers_found' then '{no_drivers_found}'
    when 'cancelled' then '{accepted,cancelled}'
    else (array['accepted', 'arrived', 'in_progress', 'completed'])
      [1:array_position(array['accepted', 'arrived', 'in_progress', 'completed'], target)] end loop
    update app.trips set status = step,
      driver_id = case when step <> 'no_drivers_found' then pg_temp.id(driver) end,
      vehicle_id = case when step <> 'no_drivers_found' then pg_temp.id(driver) end,
      accepted_at = case when step <> 'no_drivers_found' then coalesce(accepted_at, now()) end,
      arrived_at = case when step = 'arrived' then now() - interval '11 minutes' else arrived_at end,
      commission = case when step = 'completed' then 8.5 end,
      cancelled_by = case when step = 'cancelled' then 'admin' end,
      cancelled_at = case when step = 'cancelled' then now() end
    where id = t.id;
  end loop;
  return t.id;
end
$$;

-- The job, without the commit after each trip. tests/trip_races.test.mjs runs the real one.
create function pg_temp.run_matching() returns void language sql as $$
  select private.match_trip(id) from app.trips where status = 'searching' order by searching_since
$$;

-- T-STATE-1 ------------------------------------------------------------------
-- docs/ARCHITECTURE.md section 4, written out again here.
create temp table allowed (from_status text, to_status text, role text);
insert into allowed values
  ('searching', 'accepted', 'driver'), ('searching', 'no_drivers_found', 'system'),
  ('searching', 'cancelled', 'rider'), ('searching', 'cancelled', 'admin'),
  ('accepted', 'arrived', 'driver'), ('accepted', 'searching', 'driver'),
  ('accepted', 'cancelled', 'rider'), ('accepted', 'cancelled', 'admin'),
  ('arrived', 'in_progress', 'driver'), ('arrived', 'searching', 'driver'),
  ('arrived', 'cancelled', 'rider'), ('arrived', 'cancelled', 'admin'), ('arrived', 'cancelled', 'driver'),
  ('in_progress', 'completed', 'driver'), ('in_progress', 'completed', 'admin'),
  ('in_progress', 'cancelled', 'admin');
create temp table statuses as
  select unnest(array['searching', 'accepted', 'arrived', 'in_progress', 'completed', 'cancelled', 'no_drivers_found']) s;

-- Tries one move on a fresh trip, then undoes everything.
create function pg_temp.try_move(p_from text, p_to text, p_role text) returns text language plpgsql as $$
declare
  new_trip uuid;
  t app.trips;
begin
  new_trip := pg_temp.trip_in(p_from);
  select * into t from app.trips where id = new_trip;
  t := private.move_trip(t, p_to, p_role, null, pg_temp.id(11), pg_temp.id(11));
  raise exception 'result %', t.status;
exception when others then
  return replace(sqlerrm, 'result ', '');
end
$$;
select is(
  pg_temp.try_move(f.s, t.s, r),
  case when exists (select from allowed a where (a.from_status, a.to_status, a.role) = (f.s, t.s, r))
    then t.s else 'invalid_transition' end,
  format('%s: %s to %s', r, f.s, t.s))
from statuses f, statuses t, unnest(array['rider', 'driver', 'admin', 'system']) r;

-- Even the database owner can't write a move that isn't listed.
create function pg_temp.try_write(p_from text, p_to text) returns text language plpgsql as $$
declare
  t uuid;
  has_driver boolean := p_to in ('accepted', 'arrived', 'in_progress', 'completed');
begin
  t := pg_temp.trip_in(p_from);
  update app.trips set status = p_to,
    driver_id = case when has_driver then coalesce(driver_id, pg_temp.id(10)) end,
    vehicle_id = case when has_driver then coalesce(vehicle_id, pg_temp.id(10)) end,
    commission = case when p_to = 'completed' then 1 end,
    cancelled_by = case when p_to = 'cancelled' then 'admin' end,
    cancelled_at = case when p_to = 'cancelled' then now() end
  where id = t;
  raise exception 'done';
exception when others then
  return sqlerrm;
end
$$;
select is(
  pg_temp.try_write(f.s, t.s),
  case when exists (select from allowed a where (a.from_status, a.to_status) = (f.s, t.s))
    then 'done' else 'invalid_transition' end,
  format('a direct write from %s to %s', f.s, t.s))
from statuses f, statuses t where f.s <> t.s;
select pg_temp.quote(5);
select throws_ok(
  $$insert into app.trips (rider_id, vehicle_type, status, pickup, destination, distance_m, duration_s, fare,
      waiting_per_min, commission_rate, pickup_area_id, destination_area_id)
    select pg_temp.id(5), 'economy', 'no_drivers_found', pickup, destination, 1, 1, 1, 1, 0.1,
      '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'
    from app.fare_quotes limit 1$$,
  'invalid_transition', 'a trip starts by searching');

-- Every action, from every status, by everybody.
create temp table actions (action text, args text, who text, from_status text, to_status text);
insert into actions values
  ('cancel_trip', '''plans_changed''', 'rider', 'searching', 'cancelled'),
  ('cancel_trip', '''plans_changed''', 'rider', 'accepted', 'cancelled'),
  ('cancel_trip', '''plans_changed''', 'rider', 'arrived', 'cancelled'),
  ('mark_arrived', '''gps_wrong''', 'driver', 'accepted', 'arrived'),
  ('start_trip', null, 'driver', 'arrived', 'in_progress'),
  ('complete_trip', '''gps_wrong''', 'driver', 'in_progress', 'completed'),
  ('driver_cancel_trip', '''vehicle_problem''', 'driver', 'accepted', 'searching'),
  ('driver_cancel_trip', '''vehicle_problem''', 'driver', 'arrived', 'searching'),
  ('admin_cancel_trip', '''Test''', 'admin', 'searching', 'cancelled'),
  ('admin_cancel_trip', '''Test''', 'admin', 'accepted', 'cancelled'),
  ('admin_cancel_trip', '''Test''', 'admin', 'arrived', 'cancelled'),
  ('admin_cancel_trip', '''Test''', 'admin', 'in_progress', 'cancelled'),
  ('admin_complete_trip', '''Test''', 'admin', 'in_progress', 'completed');
create function pg_temp.try_action(n int, p_action text, p_args text, p_from text) returns text language plpgsql as $$
declare
  t uuid;
  answer text;
begin
  t := pg_temp.trip_in(p_from);
  answer := pg_temp.run(n, format('api.%s(%s)', p_action,
    concat_ws(', ', quote_literal(t), p_args, quote_literal(gen_random_uuid()))));
  raise exception '%', case when answer like '{%' then answer::jsonb ->> 'status' else 'refused' end
    || ', ' || (select status from app.trips where id = t);
exception when others then
  return sqlerrm;
end
$$;
select is(
  pg_temp.try_action(p.n, a.action, a.args, s.s),
  coalesce((select x.to_status || ', ' || x.to_status from actions x
            where x.action = a.action and x.who = p.who and x.from_status = s.s), 'refused, ' || s.s),
  format('%s by %s when %s', a.action, p.name, s.s))
from (select distinct action, args from actions) a, statuses s,
  (values (5, 'rider', 'the rider'), (10, 'driver', 'the driver'), (6, '', 'another rider'),
    (11, '', 'another driver'), (1, 'admin', 'operations'), (3, 'admin', 'a super admin'), (2, '', 'support')) p (n, who, name);

-- Requesting -----------------------------------------------------------------

create temp table keys as select gen_random_uuid() as a, gen_random_uuid() as b, pg_temp.quote(5) as quote;
create temp table first as select pg_temp.request(5, (select quote from keys), (select a from keys))::jsonb as answer;
create function pg_temp.first_trip() returns uuid language sql as $$
  select (answer ->> 'trip_id')::uuid from first
$$;
select is((select answer ->> 'status' from first), 'searching', 'a quote becomes a trip');
select is(
  (select array[t.fare, t.discount, t.waiting_fee, t.total_due, t.commission_rate, t.waiting_per_min]
   from app.trips t where t.id = pg_temp.first_trip()),
  array[85, 0, 0, 85, 0.1, 1]::numeric[], 'with the price of the quote and the rates of that day');
select is(
  pg_temp.request(5, (select quote from keys), (select a from keys))::jsonb, (select answer from first),
  'T-IDEM-1: the same request again gives the same answer');
select is((select count(*) from app.trips where rider_id = pg_temp.id(5)), 1::bigint, 'and no second trip');
select is(pg_temp.request(5, pg_temp.quote(5), (select a from keys)), 'idempotency_conflict',
  'T-IDEM-3: the same key with another quote');
select is(pg_temp.request(5, (select quote from keys), (select b from keys)), 'trip_active', 'one trip at a time');
select is(pg_temp.request(6, (select quote from keys), (select a from keys)), 'quote_not_found',
  'a key belongs to one person, and so does a quote');
select is(pg_temp.request(5, pg_temp.quote(5), null), 'invalid_input', 'a key is required');
select is(pg_temp.request(7, pg_temp.quote(7)), 'account_suspended', 'a suspended rider');
select is(pg_temp.request(10, gen_random_uuid()), 'not_a_rider', 'a driver');
select is(pg_temp.run(5, format('api.cancel_trip(%L, %L, %L)', pg_temp.first_trip(), 'plans_changed', (select a from keys)))::jsonb ->> 'status',
  'cancelled', 'a key is for one kind of request');
select is(pg_temp.request(5, (select quote from keys), (select a from keys))::jsonb, (select answer from first),
  'a late repeat still gives the first answer');
select is(pg_temp.request(5, (select quote from keys)), 'quote_used', 'a quote works once');
select is(
  (select string_agg(concat_ws(' ', from_status, to_status, actor_role, reason), ', ' order by id)
   from app.trip_events where trip_id = pg_temp.first_trip()),
  'searching rider, searching cancelled rider plans_changed', 'each step is written down');
update app.idempotency_keys set expires_at = now() where user_id = pg_temp.id(5) and operation = 'request_trip';
select is(pg_temp.request(5, (select quote from keys), (select a from keys)), 'quote_used',
  'an old key is forgotten, but the quote is not');
delete from app.rate_limits;
create temp table limited as select pg_temp.request(6, pg_temp.quote(6)) as answer;
update app.trips set status = 'cancelled', cancelled_by = 'admin', cancelled_at = now() where rider_id = pg_temp.id(6);
update app.rate_limits set count = 5 where subject = pg_temp.id(6)::text and action = 'trip_request';
select is(pg_temp.request(6, pg_temp.quote(6)), 'rate_limited', '5 requests in 10 minutes');
delete from app.rate_limits;

-- T-MATCH-1 ------------------------------------------------------------------
-- 10 to 14 are inside 2 km. 15 is at 3 km, 16 at 5 km and 17 at 7 km.
select pg_temp.place(n, 100 * (n - 9)) from generate_series(10, 14) n;
select pg_temp.place(15, 3000), pg_temp.place(16, 5000), pg_temp.place(17, 7000);
-- Closer than all of them, but each has a reason not to get an offer.
select pg_temp.place(18, 10, false), pg_temp.place(19, 10, true, '61 seconds');
select pg_temp.place(n, 10) from generate_series(20, 27) n;
update app.vehicles set type = 'comfort' where driver_id = pg_temp.id(20);
update app.vehicles set status = 'pending' where driver_id = pg_temp.id(21);
update app.drivers set status = 'suspended', suspended_from = 'approved' where user_id = pg_temp.id(22);
update app.driver_documents set expires_on = private.today() - 1 where driver_id = pg_temp.id(23) and kind = 'national_id';
update app.driver_documents set status = 'rejected', reject_reason = 'x' where driver_id = pg_temp.id(24) and kind = 'photo';
-- 25 is on a trip, 26 has a live offer, and 27 is the rider.
insert into app.riders (user_id) values (pg_temp.id(25)), (pg_temp.id(26)), (pg_temp.id(27));
select pg_temp.trip_in('accepted', 25, 25);
insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
values (pg_temp.trip_in('searching', 26), pg_temp.id(26), 1, 10, now() + interval '15 seconds');

create temp table matched as select (pg_temp.request(27, pg_temp.quote(27))::jsonb ->> 'trip_id')::uuid as id;
create function pg_temp.m() returns uuid language sql as $$ select id from matched $$;
select is(pg_temp.offered(pg_temp.m()), '10:pending 11:pending 12:pending 13:pending',
  'the first batch: the 4 nearest within 2 km who can take it');
select is((select array_agg(distinct expires_at - now()) from app.trip_offers where trip_id = pg_temp.m()),
  array[interval '15 seconds'], 'for 15 seconds');
select pg_temp.run_matching();
select is(pg_temp.offered(pg_temp.m()), '10:pending 11:pending 12:pending 13:pending', 'live offers are left alone');
select is(
  pg_temp.run(10, $$api.get_active_trip('driver') -> 'offer'$$)::jsonb - 'id',
  '{"vehicle_type": "economy", "pickup_distance_m": 100, "distance_m": 9000, "fare": "85.00",
    "driver_net": "76.50", "commission_rate": "0.1000", "seconds_left": 15,
    "destination_area": {"ar": "مربع", "en": "Square"}}'::jsonb,
  'DRV-4: what an offer shows. It has no exact place and nothing about the rider');
select is(pg_temp.run(14, $$api.get_active_trip('driver')$$)::jsonb, '{"trip": null, "offer": null}'::jsonb,
  'a driver without an offer sees nothing');
select is(pg_temp.run(11, format('api.reject_offer(%L)', pg_temp.offer(pg_temp.m(), 10))), 'offer_not_found',
  'an offer belongs to one driver');
select is(pg_temp.run(n, format('api.reject_offer(%L)', pg_temp.offer(pg_temp.m(), n)))::jsonb ->> 'result',
  'rejected', n || ' rejects') from generate_series(10, 12) n;
select is(pg_temp.offered(pg_temp.m()), '10:rejected 11:rejected 12:rejected 13:pending', 'one is still thinking');
select is(pg_temp.run(13, format('api.reject_offer(%L)', pg_temp.offer(pg_temp.m(), 13)))::jsonb ->> 'result', 'rejected', 'and rejects too');
select is(pg_temp.offered(pg_temp.m()), '10:rejected 11:rejected 12:rejected 13:rejected 14:pending 15:pending',
  'so the next batch goes out at once, within 4 km');
select is(pg_temp.accept(pg_temp.m(), 13)::jsonb ->> 'result', 'offer_expired', 'a rejected offer is gone');

-- T-MATCH-4: the job that expires offers hasn't run.
select pg_temp.pass(pg_temp.m(), 15);
select is(pg_temp.accept(pg_temp.m(), 14)::jsonb ->> 'result', 'offer_expired', 'an offer ends on time, job or no job');
select is(pg_temp.status(pg_temp.m()), 'searching', 'and the trip still searches');
select is(pg_temp.run(14, $$api.get_active_trip('driver') ->> 'offer'$$), 'ok', 'it is no longer shown either');
select pg_temp.run_matching();
select is(pg_temp.offered(pg_temp.m()),
  '10:rejected 11:rejected 12:rejected 13:rejected 14:expired 15:expired 16:pending', 'the third round is 6 km');
select pg_temp.pass(pg_temp.m(), 15);
select pg_temp.run_matching();
select is(pg_temp.offered(pg_temp.m()) like '%16:expired', true, 'nobody is offered it twice, or from 7 km');
select pg_temp.place(28, 5900);
select pg_temp.run_matching();
select is(pg_temp.offered(pg_temp.m()) like '%28:pending', true, 'a driver who comes online later still gets it');

-- The offer ends with the search.
select pg_temp.pass(pg_temp.m(), 140);
select pg_temp.run_matching();
select pg_temp.place(29, 5900);
select pg_temp.run_matching();
select is((select expires_at - now() from app.trip_offers where id = pg_temp.offer(pg_temp.m(), 29)),
  interval '10 seconds', 'an offer never outlasts the search');
-- T-MATCH-2
select pg_temp.pass(pg_temp.m(), 9);
select pg_temp.run_matching();
select is(pg_temp.status(pg_temp.m()), 'searching', 'after 179 seconds it still searches');
select pg_temp.pass(pg_temp.m(), 1);
select pg_temp.run_matching();
select is(pg_temp.status(pg_temp.m()), 'no_drivers_found', 'after 180 seconds it ends');
select is((select concat_ws(' ', to_status, actor_role, actor_id) from app.trip_events where trip_id = pg_temp.m() order by id desc limit 1),
  'no_drivers_found system', 'by the system');
select is((select count(*) from app.trip_offers where trip_id = pg_temp.m() and status = 'pending'), 0::bigint, 'without live offers');
select is(pg_temp.accept(pg_temp.m(), 29)::jsonb ->> 'result', 'trip_ended', 'and a late driver is told so');
select is(pg_temp.request(27, pg_temp.quote(27))::jsonb ->> 'status', 'searching', 'the rider can try again at once');
update app.trips set status = 'cancelled', cancelled_by = 'admin', cancelled_at = now() where status = 'searching';
update app.trip_offers set status = 'superseded' where status = 'pending';

-- Settings change the batch, the time and the radius.
update app.driver_presence set is_online = false where driver_id in (pg_temp.id(26), pg_temp.id(27));
update app.app_settings set value = '2' where key = 'offer_batch_size';
update app.app_settings set value = '20' where key = 'offer_seconds';
update app.app_settings set value = '[250, 350]' where key = 'search_radius_m';
truncate matched;
insert into matched select (pg_temp.request(5, pg_temp.quote(5))::jsonb ->> 'trip_id')::uuid;
select is(pg_temp.offered(pg_temp.m()), '10:pending 11:pending', 'batches of 2 within 250 m');
select pg_temp.pass(pg_temp.m(), 19);
select pg_temp.run_matching();
select is(pg_temp.offered(pg_temp.m()), '10:pending 11:pending', 'for 20 seconds');
select pg_temp.pass(pg_temp.m(), 1);
select pg_temp.run_matching();
select is(pg_temp.offered(pg_temp.m()), '10:expired 11:expired 12:pending', 'then within 350 m');
update app.app_settings set value = '4' where key = 'offer_batch_size';
update app.app_settings set value = '15' where key = 'offer_seconds';
update app.app_settings set value = '[2000, 4000, 6000]' where key = 'search_radius_m';

-- One broken trip doesn't stop the others.
create function pg_temp.break_one() returns trigger language plpgsql as $$
begin
  if new.rider_id = pg_temp.id(6) then raise exception 'broken'; end if;
  return new;
end
$$;
create temp table broken as select pg_temp.trip_in('searching', 6) id;
create trigger a_break before update on app.trips for each row execute function pg_temp.break_one();
select pg_temp.pass(pg_temp.m(), 20);
select lives_ok('select pg_temp.run_matching()', 'the job survives a trip that fails');
select ok(pg_temp.offered(pg_temp.m()) like '%13:pending%', 'and serves the next one');
drop trigger a_break on app.trips;
update app.trips set status = 'cancelled', cancelled_by = 'admin', cancelled_at = now() where id = (select id from broken);

-- Accepting ------------------------------------------------------------------

select is(pg_temp.run(5, format('api.accept_offer(%L, %L)', pg_temp.offer(pg_temp.m(), 13), gen_random_uuid())),
  'not_a_driver', 'a rider cannot accept');
select is(pg_temp.run(10, format('api.accept_offer(%L, %L)', pg_temp.offer(pg_temp.m(), 13), gen_random_uuid())),
  'offer_not_found', 'nor another driver');
-- Checked again when the driver accepts.
create function pg_temp.accept_after(change text) returns text language plpgsql as $$
begin
  execute change;
  raise exception '%', pg_temp.accept(pg_temp.m(), 13);
exception when others then
  return sqlerrm;
end
$$;
select is(pg_temp.accept_after(format(change, pg_temp.id(13))), 'not_eligible', reason)
from (values
  ('update app.driver_presence set is_online = false where driver_id = %L', 'went offline'),
  ('update app.driver_documents set expires_on = private.today() - 1 where driver_id = %L and kind = ''national_id''', 'a document expired'),
  ('update app.vehicles set status = ''replaced'' where driver_id = %L', 'changed the vehicle'),
  ('update app.vehicles set type = ''comfort'' where driver_id = %L', 'has another type of vehicle')) v (change, reason);
select is(pg_temp.accept_after(format('update app.drivers set status = ''suspended'', suspended_from = ''approved'' where user_id = %L', pg_temp.id(13))),
  'account_suspended', 'suspended meanwhile');
select is(pg_temp.accept_after('select pg_temp.trip_in(''accepted'', 6, 13)'), 'driver_busy', 'took another trip meanwhile');
select is(pg_temp.accept_after(format('update app.riders set status = ''suspended'' where user_id = %L', pg_temp.id(5)))::jsonb ->> 'result',
  'trip_ended', 'the rider was suspended meanwhile');

create temp table accepted as select gen_random_uuid() as key;
select is(pg_temp.accept(pg_temp.m(), 13, (select key from accepted))::jsonb - 'trip_id',
  '{"result": "accepted", "status": "accepted", "assignment_no": 1}'::jsonb, 'a driver accepts');
select is(pg_temp.accept(pg_temp.m(), 13, (select key from accepted))::jsonb ->> 'result', 'accepted', 'again, with the same key');
select is(pg_temp.accept(pg_temp.m(), 13)::jsonb ->> 'result', 'accepted', 'or with a new one');
select is(pg_temp.accept(pg_temp.m(), 14)::jsonb ->> 'result', 'trip_taken', 'the others lose, which is no error');
select ok(pg_temp.offered(pg_temp.m()) like '%13:accepted 14:superseded%', 'their offers are closed');

-- What each side sees --------------------------------------------------------

select is(
  pg_temp.run(5, $$api.get_active_trip('rider') -> 'trip'$$)::jsonb - 'id' - 'accepted_at' - 'arrived_at',
  '{"status": "accepted", "assignment_no": 1, "redispatch_count": 0, "vehicle_type": "economy", "distance_m": 9000,
    "fare": "85.00", "waiting_fee": "0.00", "discount": "0.00", "total_due": "85.00", "search_seconds_left": null,
    "pickup": {"lat": 10.5, "lon": 11.5, "address": null}, "destination": {"lat": 10.55, "lon": 11.55, "address": null},
    "driver": {"name": "Person13", "rating": null,
      "vehicle": {"make_model": "Test car", "colour": "White", "plate": "test 13"}}}'::jsonb,
  'the rider sees a first name and the car, and no phone, id or commission');
select is(
  pg_temp.run(13, $$api.get_active_trip('driver') -> 'trip'$$)::jsonb - 'id' - 'accepted_at' - 'arrived_at',
  '{"status": "accepted", "assignment_no": 1, "redispatch_count": 0, "vehicle_type": "economy", "distance_m": 9000,
    "fare": "85.00", "waiting_fee": "0.00", "discount": "0.00", "total_due": "85.00", "commission_rate": "0.1000",
    "driver_net": "76.50", "pickup": {"lat": 10.5, "lon": 11.5, "address": null}, "destination": {"lat": 10.55, "lon": 11.55, "address": null},
    "rider": {"name": "Person5", "rating": null}}'::jsonb,
  'the driver sees a first name and the places');
select is(pg_temp.run(14, $$api.get_active_trip('driver') -> 'trip'$$), 'null', 'other drivers see nothing');
select is(pg_temp.run(5, $$api.get_active_trip('driver')$$), 'not_a_driver', 'a rider is no driver');
select is(pg_temp.run(5, $$api.get_active_trip('admin')$$), 'invalid_input', 'there are two apps');

-- The trip -------------------------------------------------------------------

create function pg_temp.act(n int, action text, variadic args text[]) returns text language sql as $$
  select pg_temp.run(n, format('api.%s(%s)', action, array_to_string(array(
    select quote_nullable(a) from unnest(array[pg_temp.m()::text] || args || gen_random_uuid()::text) with ordinality x (a, i) order by i), ', ')))
$$;
-- 13 is 400 m from the pickup.
select is(pg_temp.act(13, 'mark_arrived', null), 'far_from_pickup', 'more than 300 m away needs a reason');
select is(pg_temp.act(13, 'mark_arrived', 'because'), 'invalid_input', 'one of the known ones');
select pg_temp.place(13, 290, true, '61 seconds');
select is(pg_temp.act(13, 'mark_arrived', null), 'far_from_pickup', 'an old position proves nothing');
select pg_temp.place(13, 290);
select is(pg_temp.act(13, 'mark_arrived', 'gps_wrong')::jsonb ->> 'status', 'arrived', 'close enough');
select is((select flags from app.trips where id = pg_temp.m()), '{}', 'so nothing to check, whatever the app sent');
select is(pg_temp.act(13, 'driver_cancel_trip', 'rider_no_show'), 'too_early', 'no no-show before 10 minutes');
select pg_temp.pass(pg_temp.m(), 599);
select is(pg_temp.act(13, 'driver_cancel_trip', 'rider_no_show'), 'too_early', 'not even a second');
select is(pg_temp.act(13, 'start_trip', variadic '{}')::jsonb ->> 'status', 'in_progress', 'the rider came');
select is((select array[waiting_fee, total_due] from app.trips where id = pg_temp.m()), array[5, 90]::numeric[],
  'PAY-1: 4:59 paid minutes at 1.00 are 5');
update app.pricing_rules set effective_to = now() where id = '00000000-0000-4000-b000-000000000001';
select is(pg_temp.act(5, 'cancel_trip', 'plans_changed'), 'invalid_transition', 'a rider cannot cancel now');
select is(pg_temp.act(13, 'complete_trip', null), 'far_from_destination', 'more than 500 m away needs a reason');
select is(pg_temp.act(13, 'complete_trip', 'rider_request')::jsonb - 'trip_id',
  '{"status": "completed", "assignment_no": 1, "gross": "90.00", "total_due": "90.00", "commission": "9.00", "driver_net": "81.00"}'::jsonb,
  'the end, with the amounts');
select is((select flags from app.trips where id = pg_temp.m()), '{completed_far}', 'flagged for review');
select is(
  (select string_agg(concat_ws(' ', to_status, actor_role, right(actor_id::text, 2), reason), ', ' order by id)
   from app.trip_events where trip_id = pg_temp.m()),
  'searching rider 05, accepted driver 13, arrived driver 13, in_progress driver 13, completed driver 13 rider_request',
  'the whole trip is written down');
select is(pg_temp.accept(pg_temp.m(), 13)::jsonb, '{"result": "trip_ended"}'::jsonb, 'accepting it again with a new key says that it is over');
select is(pg_temp.accept(pg_temp.m(), 14)::jsonb ->> 'result', 'trip_taken', 'and for the others it was taken');
select is(pg_temp.run(5, $$api.get_active_trip('rider')$$)::jsonb, '{"trip": null}'::jsonb, 'nobody sees it afterwards');
select is(pg_temp.run(13, $$api.get_active_trip('driver')$$)::jsonb, '{"trip": null, "offer": null}'::jsonb, 'neither does the driver');
select throws_ok(format('update app.trips set %s where id = %L', change, pg_temp.m()), 'trip_fixed', 'an ended trip keeps: ' || change)
from unnest(array['fare = 1', 'waiting_fee = 0', 'commission = 0', 'commission_rate = 0', 'discount = 5']) change;
select throws_ok('update app.trip_events set reason = null', 'append_only', 'events never change');
select throws_ok('delete from app.trip_events', 'append_only', 'or go away');

-- A no-show ------------------------------------------------------------------

truncate matched;
insert into matched select pg_temp.trip_in('arrived', 5, 13);
select is(pg_temp.act(13, 'driver_cancel_trip', 'rider_no_show')::jsonb ->> 'status', 'cancelled', 'after 10 minutes the trip ends');
select is((select concat_ws(' ', cancelled_by, cancel_reason) from app.trips where id = pg_temp.m()), 'driver rider_no_show', 'as a no-show');
truncate matched;
insert into matched select pg_temp.trip_in('accepted', 5, 13);
select is(pg_temp.act(13, 'driver_cancel_trip', 'rider_no_show'), 'invalid_transition', 'never before arriving');
select is(pg_temp.act(13, 'driver_cancel_trip', null), 'invalid_input', 'a driver needs a reason');
select is(pg_temp.act(13, 'driver_cancel_trip', 'bored'), 'invalid_input', 'and a known one');
select is(pg_temp.act(5, 'cancel_trip', 'bored'), 'invalid_input', 'so does a rider');
select is(pg_temp.act(5, 'cancel_trip', 'wrong_place')::jsonb ->> 'status', 'cancelled', 'who may then cancel');

-- T-MATCH-3 ------------------------------------------------------------------

update app.driver_presence set is_online = driver_id in (pg_temp.id(10), pg_temp.id(11), pg_temp.id(12));
update app.app_settings set value = '1' where key = 'offer_batch_size';
delete from app.rate_limits;
insert into app.pricing_rules
  (id, service_area_id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min, commission_rate, effective_from)
values ('00000000-0000-4000-b000-000000000002', '00000000-0000-4000-a000-000000000001',
  'economy', 15, 5, 0.75, 30, 1, 0.1, now());
truncate matched;
insert into matched select (pg_temp.request(5, pg_temp.quote(5))::jsonb ->> 'trip_id')::uuid;
select is(pg_temp.accept(pg_temp.m(), 10)::jsonb ->> 'result', 'accepted', 'the first driver');
select pg_temp.pass(pg_temp.m(), 170);
select is(pg_temp.act(10, 'driver_cancel_trip', 'vehicle_problem')::jsonb ->> 'status', 'searching', 'cancels');
select is(pg_temp.offered(pg_temp.m()), '10:accepted 11:pending', 'so the next one is asked at once, and never the first again');
select is((select array[(driver_id is null)::text, assignment_no::text, redispatch_count::text] from app.trips where id = pg_temp.m()),
  '{true,1,1}', 'the trip has no driver');
select is(pg_temp.act(10, 'mark_arrived', 'gps_wrong'), 'trip_not_found', 'who cancelled has lost the trip');
select is((select pg_temp.run(5, $$api.get_active_trip('rider') #>> '{trip,search_seconds_left}'$$)), '180', 'the search starts again');
select is(pg_temp.accept(pg_temp.m(), 11)::jsonb ->> 'assignment_no', '2', 'the second driver has a new number');
select pg_temp.act(11, 'mark_arrived', 'gps_wrong');
select is(pg_temp.act(11, 'driver_cancel_trip', 'pickup_unreachable')::jsonb ->> 'status', 'searching', 'cancels after arriving');
select is((select arrived_at from app.trips where id = pg_temp.m()), null, 'the waiting time starts again too');
select is(pg_temp.accept(pg_temp.m(), 12)::jsonb ->> 'result', 'accepted', 'the third driver');
select is(pg_temp.act(12, 'driver_cancel_trip', 'pickup_too_far')::jsonb ->> 'status', 'no_drivers_found', 'cancels, and that was the last');
select is(
  (select string_agg(to_status, ' ' order by id) from app.trip_events where trip_id = pg_temp.m()),
  'searching accepted searching accepted arrived searching accepted searching no_drivers_found', 'by the listed moves only');

-- Drivers who lost the race never refused, so they are asked again. One who rejected isn't.
delete from app.rate_limits;
update app.app_settings set value = '3' where key = 'offer_batch_size';
truncate matched;
insert into matched select (pg_temp.request(5, pg_temp.quote(5))::jsonb ->> 'trip_id')::uuid;
select is(pg_temp.offered(pg_temp.m()), '10:pending 11:pending 12:pending', 'three drivers are asked');
select pg_temp.run(12, format('api.reject_offer(%L)', pg_temp.offer(pg_temp.m(), 12)));
create temp table lost as select pg_temp.offer(pg_temp.m(), 11) as id;
select pg_temp.accept(pg_temp.m(), 10);
select pg_temp.act(10, 'driver_cancel_trip', 'vehicle_problem');
select is(
  (select string_agg(right(driver_id::text, 2) || ':' || status, ' ' order by driver_id, status desc)
   from app.trip_offers where trip_id = pg_temp.m()),
  '10:accepted 11:superseded 11:pending 12:rejected', 'the one who lost is asked again, and nobody else');
select is(pg_temp.run(11, format('api.accept_offer(%L, %L)', (select id from lost), gen_random_uuid()))::jsonb ->> 'result',
  'trip_taken', 'the old offer stays closed');
select is(pg_temp.accept(pg_temp.m(), 11)::jsonb ->> 'result', 'accepted', 'the new one works');
select pg_temp.act(5, 'cancel_trip', 'plans_changed');

-- The waiting fee stops growing: 5 minutes are free, then at most 10 are paid.
create function pg_temp.fee_after(seconds int) returns text language plpgsql as $$
declare
  t uuid;
begin
  t := pg_temp.trip_in('arrived', 6, 14);
  update app.trips set arrived_at = now() - make_interval(secs => seconds) where id = t;
  perform pg_temp.run(14, format('api.start_trip(%L, %L)', t, gen_random_uuid()));
  raise exception '%', (select waiting_fee from app.trips where id = t);
exception when others then
  return sqlerrm;
end
$$;
select is(pg_temp.fee_after(300), '0.00', '5 minutes cost nothing');
select is(pg_temp.fee_after(840), '9.00', '14 minutes cost 9');
select is(pg_temp.fee_after(900), '10.00', '15 minutes cost 10');
select is(pg_temp.fee_after(7200), '10.00', 'and so do 2 hours');

-- RID-5: cancelling often ----------------------------------------------------

delete from app.rate_limits;
create function pg_temp.accepted_then_cancelled(status text) returns text language plpgsql as $$
begin
  truncate matched;
  insert into matched select pg_temp.trip_in(status, 6, 14);
  return pg_temp.act(6, 'cancel_trip', 'plans_changed');
end
$$;
select pg_temp.accepted_then_cancelled('searching') from generate_series(1, 6);
select is((select blocked_until from app.riders where user_id = pg_temp.id(6)), null, 'cancelling before anyone accepts is free');
select pg_temp.accepted_then_cancelled('accepted') from generate_series(1, 4);
select is((select blocked_until from app.riders where user_id = pg_temp.id(6)), null, 'and 4 times after');
select is(pg_temp.accepted_then_cancelled('arrived')::jsonb ->> 'blocked', 'true', 'the fifth time blocks');
select is((select blocked_until - now() from app.riders where user_id = pg_temp.id(6)), interval '2 hours', 'for 2 hours');
select is(pg_temp.request(6, pg_temp.quote(6)), 'rider_blocked', 'no trip meanwhile');
update app.riders set blocked_until = now() where user_id = pg_temp.id(6);
select is(pg_temp.request(6, pg_temp.quote(6))::jsonb ->> 'status', 'searching', 'and then it is over');
update app.trips set cancelled_at = now() - interval '25 hours' where rider_id = pg_temp.id(6) and status = 'cancelled';
update app.trips set status = 'cancelled', cancelled_by = 'admin', cancelled_at = now() where rider_id = pg_temp.id(6) and status = 'searching';
select is(pg_temp.accepted_then_cancelled('accepted')::jsonb ->> 'blocked', 'false', 'old cancellations stop counting');

-- Staff ----------------------------------------------------------------------

truncate matched;
insert into matched select pg_temp.trip_in('in_progress', 6, 14);
select is(pg_temp.act(1, 'admin_cancel_trip', ' '), 'reason_required', 'staff need a reason');
select is(pg_temp.act(1, 'admin_complete_trip', 'The phone was lost')::jsonb ->> 'status', 'completed', 'staff can finish a trip');
select is((select commission from app.trips where id = pg_temp.m()), 8.5, 'with the usual amounts');
select is(
  (select concat_ws(' ', role, action, target_type, before ->> 'status', after ->> 'status', reason)
   from app.audit_log where target_id = pg_temp.m()::text),
  'operations trip.complete trip in_progress completed The phone was lost', 'and it is in the audit log');

-- The safeguards behind the functions ----------------------------------------

select pg_temp.trip_in('accepted', 6, 14);
select throws_ok('select pg_temp.trip_in(''searching'', 6)', '23505', null, 'one active trip per rider');
select throws_ok('select pg_temp.trip_in(''accepted'', 5, 14)', '23505', null, 'one active trip per driver');
select throws_ok('update app.trips set driver_id = null where status = ''accepted''', 'invalid_transition', 'a driver never changes without a move');
insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
values (pg_temp.trip_in('searching', 5), pg_temp.id(15), 1, 1, now());
select throws_ok($$insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
  select id, pg_temp.id(15), 1, 1, now() from app.trips where rider_id = pg_temp.id(6) limit 1$$,
  '23505', null, 'one live offer per driver');
update app.trip_offers set status = 'expired' where driver_id = pg_temp.id(15);
select throws_ok($$insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
  select trip_id, driver_id, 2, 1, now() from app.trip_offers where driver_id = pg_temp.id(15) order by created_at desc, status limit 1$$,
  '23505', null, 'a driver whose offer ran out is not asked again');
select ok(not has_function_privilege(r, f, 'execute'), r || ' cannot call ' || f)
from unnest(array['anon', 'authenticated', 'service_role']) r,
  unnest(array['private.match_trip(uuid)', 'private.dispatch_trip(uuid)',
    'private.move_trip(app.trips, text, text, text, uuid, uuid)']) f;
select ok((select schedule = '5 seconds' and command like '%private.match_trip%commit;%' from cron.job where jobname = 'match-trips' and active), 'the job is scheduled');

select * from finish();
rollback;
