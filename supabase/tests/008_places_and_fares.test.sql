-- RID-13, PAY-1, T-FARE-1 and T-FARE-2: service area, saved places, prices and quotes.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

-- 1 support, 5 rider, 6 other rider, 7 suspended rider, 8 driver only.
insert into auth.users (id, phone, email)
select ('00000000-0000-4000-8000-00000000000' || n)::uuid,
       case when n > 4 then '20100000000' || n end,
       case when n <= 4 then n || '@example.test' end
from unnest(array[1, 5, 6, 7, 8]) n;
insert into auth.sessions (id, user_id)
select ('00000000-0000-4000-9000-00000000000' || n)::uuid,
       ('00000000-0000-4000-8000-00000000000' || n)::uuid
from unnest(array[1, 5, 6, 7, 8]) n;
insert into app.staff (user_id, role) values ('00000000-0000-4000-8000-000000000001', 'support');
insert into app.profiles (id, display_name, locale)
select ('00000000-0000-4000-8000-00000000000' || n)::uuid, 'Person ' || n, 'en'
from generate_series(5, 8) n;
insert into app.riders (user_id, status) values
  ('00000000-0000-4000-8000-000000000005', 'active'),
  ('00000000-0000-4000-8000-000000000006', 'active'),
  ('00000000-0000-4000-8000-000000000007', 'suspended');
insert into app.drivers (user_id) values ('00000000-0000-4000-8000-000000000008');

create function pg_temp.id(n int) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-00000000000' || n)::uuid
$$;
-- Runs one expression as that person and keeps its effects. Returns the result, or the error.
create function pg_temp.run(n int, expression text, as_role text default 'authenticated') returns text
language plpgsql as $$
declare
  result text;
begin
  perform set_config('request.jwt.claims', json_build_object(
    'sub', pg_temp.id(n), 'role', 'authenticated', 'aal', 'aal2',
    'session_id', '00000000-0000-4000-9000-00000000000' || n)::text, true);
  perform set_config('role', as_role, true);
  begin
    execute 'select ' || expression into result;
  exception when others then
    result := sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  return coalesce(result, 'ok');
end
$$;

-- The test has its own area and prices, whatever sample data is loaded.
delete from app.fare_quotes;
delete from app.pricing_rules;
delete from app.service_areas;
insert into app.service_areas (id, name_ar, name_en, boundary, active) values
  ('00000000-0000-4000-a000-000000000001', 'مربع', 'Square',
   'SRID=4326;MULTIPOLYGON(((31 30, 32 30, 32 31, 31 31, 31 30)))', true),
  ('00000000-0000-4000-a000-000000000002', 'مقفول', 'Closed',
   'SRID=4326;MULTIPOLYGON(((33 30, 34 30, 34 31, 33 31, 33 30)))', false);
insert into app.pricing_rules
  (id, service_area_id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min, commission_rate, effective_from)
select ('00000000-0000-4000-b000-00000000000' || n)::uuid, '00000000-0000-4000-a000-000000000001',
  t, b, k, m, least_fare, 1, 0.1, now() - interval '1 day'
from (values (1, 'economy', 15, 5, 0.75, 30), (2, 'comfort', 25, 7, 1, 45), (3, 'motorbike', 8, 3, 0.4, 15))
  v (n, t, b, k, m, least_fare);

-- T-FARE-1: fares ------------------------------------------------------------

create function pg_temp.fare(b numeric, k numeric, m numeric, least_fare numeric, distance int, seconds int)
returns numeric language sql as $$
  select private.fare(b, k, m, least_fare, distance, seconds)
$$;
select is(pg_temp.fare(15, 5, 0.75, 30, 10000, 1200), 80::numeric, 'base, distance and time add up');
select is(pg_temp.fare(15, 5, 0.75, 30, 1000, 60), 30::numeric, 'a short trip costs the minimum');
select is(pg_temp.fare(15, 5, 0.75, 30, 3000, 0), 30::numeric, 'exactly the minimum');
select is(pg_temp.fare(15, 5, 0.75, 30, 3099, 0), 30::numeric, '30.495 rounds down');
select is(pg_temp.fare(15, 5, 0.75, 30, 3100, 0), 31::numeric, '30.50 rounds up, away from zero');
select is(pg_temp.fare(0, 0, 3, 0, 0, 10), 1::numeric, 'a half made of thirds of a minute is exact');
select is(pg_temp.fare(0, 0, 0, 12.5, 0, 0), 13::numeric, 'the minimum is rounded too');

select is(private.waiting_fee(0, 300, 1), 0::numeric, 'no waiting, no fee');
select is(private.waiting_fee(300, 300, 1), 0::numeric, 'the last free second');
select is(private.waiting_fee(329, 300, 1), 0::numeric, '29 seconds round down');
select is(private.waiting_fee(330, 300, 1), 1::numeric, '30 seconds round up');
select is(private.waiting_fee(600, 300, 1.5), 8::numeric, '5 paid minutes at 1.50 are 7.50, rounded to 8');

select is(private.promo_discount('fixed', 15, null, 85), 15::numeric, 'a fixed discount');
select is(private.promo_discount('fixed', 100, null, 85), 85::numeric, 'never above the fare');
select is(private.promo_discount('percent', 15, null, 85), 12::numeric, '12.75 rounds down');
select is(private.promo_discount('percent', 50, 20, 85), 20::numeric, 'capped');
select is(private.promo_discount('percent', 50, 19.99, 85), 19::numeric, 'a cap is rounded down too');
select is(private.promo_discount('percent', 100, null, 85), 85::numeric, 'the whole fare');
select is(private.promo_discount('unknown', 10, null, 85), 0::numeric, 'an unknown kind takes nothing off');
select is(private.promo_discount('fixed', null, null, 85), 0::numeric, 'a missing value takes nothing off');
select is(private.promo_discount('fixed', -10, null, 85), 0::numeric, 'a discount never adds to the fare');

select is(
  private.trip_amounts(100, 0, 20, 0.1),
  '{"gross": "100.00", "total_due": "80.00", "commission": "10.00", "driver_net": "90.00"}'::jsonb,
  'the example in ARCHITECTURE.md: the driver earns the same as without the promo');
select is(
  private.trip_amounts(85, 8, 85, 0.1),
  '{"gross": "93.00", "total_due": "8.00", "commission": "9.30", "driver_net": "83.70"}'::jsonb,
  'waiting is paid even with a full discount');
select is(private.trip_amounts(45, 0, 0, 0.1230) ->> 'commission', '5.54', '5.535 rounds away from zero');

-- Prices ---------------------------------------------------------------------

select throws_ok($$
  insert into app.pricing_rules
    (service_area_id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min, commission_rate, effective_from)
  values ('00000000-0000-4000-a000-000000000001', 'economy', 1, 1, 1, 1, 1, 0.1, now())$$,
  '23P01', null, 'two versions of one price cannot overlap');
select throws_ok(
  $$update app.pricing_rules set per_km = 1 where vehicle_type = 'economy'$$,
  'pricing_rule_fixed', 'a price cannot be edited');
select throws_ok(
  $$update app.pricing_rules set effective_to = now() - interval '1 hour' where vehicle_type = 'economy'$$,
  'pricing_rule_fixed', 'a price cannot end in the past');
select throws_ok($$
  insert into app.pricing_rules (service_area_id, vehicle_type, base, per_km, per_min, minimum,
    waiting_per_min, commission_rate, effective_from, effective_to)
  values ('00000000-0000-4000-a000-000000000001', 'economy', 1, 1, 1, 1, 1, 1.1, '2020-01-01', '2020-01-02')$$,
  '23514', null, 'a rate above 100% is refused');
insert into app.pricing_rules (service_area_id, vehicle_type, base, per_km, per_min, minimum,
  waiting_per_min, commission_rate, effective_from, effective_to)
values ('00000000-0000-4000-a000-000000000001', 'economy', 1, 1, 1, 1, 1, 0.1, '2020-01-01', '2020-01-02');
select throws_ok(
  $$update app.pricing_rules set effective_to = '2020-01-03' where effective_from = '2020-01-01'$$,
  'pricing_rule_fixed', 'an ended price cannot be extended');
select throws_ok(
  $$update app.pricing_rules set effective_to = null where effective_from = '2020-01-01'$$,
  'pricing_rule_fixed', 'an ended price cannot be opened again');

-- Service area ---------------------------------------------------------------

select is(
  pg_temp.run(5, $$api.points_in_area('[{"lat": 30.5, "lon": 31.5}, {"lat": 29, "lon": 31.5},
    {"lat": 30.5, "lon": 33.5}, {"lat": 30, "lon": 31}]')$$)::jsonb,
  '[true, false, false, true]'::jsonb,
  'inside, outside, in a closed area, and on the corner');
select is(pg_temp.run(5, format('api.points_in_area(%L)', bad)), 'invalid_input', 'refuses ' || bad)
from unnest(array['{}', '[1]', '[{"lat": 30}]', '[{"lat": "a", "lon": 31}]', '[{"lat": 91, "lon": 31}]',
  '[{"lat": 30, "lon": 181}]', '[{"lat": null, "lon": 31}]', '[{"lat": 1e999, "lon": 31}]']) bad;
select is(
  pg_temp.run(5, format('api.points_in_area(%L)',
    (select jsonb_agg('{"lat": 30, "lon": 31}'::jsonb) from generate_series(1, 21)))),
  'invalid_input', 'at most 20 points at once');
select is(pg_temp.run(8, $$api.points_in_area('[]')$$), 'not_a_rider', 'riders only');

-- Place search ---------------------------------------------------------------

select is(pg_temp.run(8, 'api.start_place_search()'), 'not_a_rider', 'a driver cannot search');
select is(pg_temp.run(7, 'api.start_place_search()'), 'account_suspended', 'nor a suspended rider');
select is(
  (select array_agg(distinct pg_temp.run(5, 'api.start_place_search()')) from generate_series(1, 60)),
  array['ok'], '60 searches in 10 minutes');
select is(pg_temp.run(5, 'api.start_place_search()'), 'rate_limited', 'and no more');
select is(pg_temp.run(6, 'api.start_place_search()'), 'ok', 'other riders are unaffected');
update app.rate_limits set window_start = now() - interval '10 minutes' where action = 'place_search';
select is(pg_temp.run(5, 'api.start_place_search()'), 'ok', 'the limit ends after 10 minutes');

-- Saved places ---------------------------------------------------------------

create function pg_temp.save(n int, place_id text, kind text, name text, address text default '12 Road 9, Maadi',
  lat numeric default 30.5, lon numeric default 31.5) returns text language sql as $$
  select pg_temp.run(n, format('api.save_place(%L, %L, %L, %L, %L, %L, %L)',
    place_id, kind, name, address, 'abc123', lat, lon))
$$;
select is(pg_temp.run(5, 'api.get_saved_places()'), '[]', 'nothing saved yet');
select is(
  pg_temp.save(5, null, 'home', null)::jsonb #- '{0,id}',
  '[{"kind": "home", "name": null, "address": "12 Road 9, Maadi", "place_id": "abc123",
     "lat": 30.5, "lon": 31.5, "in_area": true}]'::jsonb,
  'saves home');
select is(
  jsonb_path_query_array(pg_temp.save(5, null, 'home', null, 'New home', 29)::jsonb, '$[*].address'),
  '["New home"]'::jsonb, 'saving home again replaces it');
select is(pg_temp.run(5, 'api.get_saved_places()')::jsonb #>> '{0,in_area}', 'false', 'and is outside the area now');
select ok(pg_temp.save(5, null, 'other', '  The   Gym ') like '%"The Gym"%', 'saves another place, with a tidy name');
select ok(pg_temp.save(5, null, 'work', null) like '%"work"%', 'saves work');
select is(
  jsonb_path_query_array(pg_temp.run(5, 'api.get_saved_places()')::jsonb, '$[*].kind'),
  '["home", "work", "other"]'::jsonb, 'home and work come first');
select is(pg_temp.save(5, null, 'other', bad), 'invalid_name', format('refuses the name %L', bad))
from unnest(array[null, '', ' ', '123', E'a\u202eb', repeat('a', 41)]) bad;
select is(pg_temp.save(5, null, 'home', 'Name'), 'invalid_input', 'home has no name of its own');
select is(pg_temp.save(5, null, 'gym', 'Gym'), 'invalid_input', 'refuses another kind');
select is(pg_temp.save(5, null, 'work', null, ''), 'invalid_input', 'refuses an empty address');
select is(pg_temp.save(5, null, 'work', null, 'x', 95), 'invalid_input', 'refuses an impossible place');

create temp table gym as
  select id::text from app.saved_places where rider_id = pg_temp.id(5) and kind = 'other';
select is(pg_temp.save(6, (select id from gym), 'other', 'Mine'), 'place_not_found', 'no one can change it but its owner');
select is(pg_temp.run(6, format('api.delete_place(%L)', (select id from gym))), '[]', 'or delete it');
select is(pg_temp.run(6, 'api.get_saved_places()'), '[]', 'or see it');
select is((select name from app.saved_places where id::text = (select id from gym)), 'The Gym', 'it is unchanged');
select ok(pg_temp.save(5, (select id from gym), 'other', 'Club') like '%"Club"%', 'the owner renames it');
select is(
  jsonb_array_length(pg_temp.run(5, format('api.delete_place(%L)', (select id from gym)))::jsonb),
  2, 'the owner deletes it');
select is(
  jsonb_array_length(pg_temp.run(5, format('api.delete_place(%L)', (select id from gym)))::jsonb),
  2, 'deleting it again changes nothing');
select pg_temp.save(5, null, 'other', 'Place ' || n) from generate_series(1, 18) n;
select is(pg_temp.save(5, null, 'other', 'One more'), 'place_limit', 'at most 20 places');
select ok(pg_temp.save(5, null, 'work', null) like '%"work"%', 'a full list can still be changed');
select is(pg_temp.save(8, null, 'home', null), 'not_a_rider', 'a driver has no saved places');
select is(pg_temp.save(7, null, 'home', null), 'account_suspended', 'nor a suspended rider');

-- Quotes ---------------------------------------------------------------------

create function pg_temp.start(n int, plat numeric, plon numeric, dlat numeric, dlon numeric)
returns text language sql as $$
  select pg_temp.run(n, format('api.start_quote(%L, %L, %L, %L)', plat, plon, dlat, dlon))
$$;
select is(pg_temp.start(5, 30.5, 31.5, 30.6, 31.6), pg_temp.id(5)::text, 'names the rider who asks');
select is(pg_temp.start(5, 29, 31.5, 30.6, 31.6), 'pickup_outside_area', 'pickup outside');
select is(pg_temp.start(5, 30.5, 31.5, 29, 31.6), 'destination_outside_area', 'destination outside');
select is(pg_temp.start(5, 30.5, 31.5, 30.5005, 31.5), 'places_too_close', 'about 55 m apart');
select is(pg_temp.start(5, 95, 31.5, 30.6, 31.6), 'invalid_input', 'an impossible place');
select is(pg_temp.start(5, null, 31.5, 30.6, 31.6), 'invalid_input', 'a missing number');
select is(pg_temp.start(8, 30.5, 31.5, 30.6, 31.6), 'not_a_rider', 'a driver');
select is(pg_temp.start(7, 30.5, 31.5, 30.6, 31.6), 'account_suspended', 'a suspended rider');
select pg_temp.start(6, 30.5, 31.5, 30.6, 31.6) from generate_series(1, 20);
select is(pg_temp.start(6, 30.5, 31.5, 30.6, 31.6), 'rate_limited', '20 quotes in 10 minutes');
delete from app.rate_limits where action in ('place_search', 'fare_quote');
update app.rate_limits set count = 300 where action = 'place_search_day';
update app.rate_limits set count = 100 where action = 'fare_quote_day';
select is(pg_temp.run(5, 'api.start_place_search()'), 'rate_limited', '300 searches in a day');
select is(pg_temp.start(6, 30.5, 31.5, 30.6, 31.6), 'rate_limited', '100 quotes in a day');
delete from app.rate_limits;

create function pg_temp.quotes(distance int, seconds int, n int default 5) returns text language sql as $$
  select pg_temp.run(1, format('api.save_quotes(%L, 30.5, 31.5, 30.6, 31.6, %s, %s)',
    pg_temp.id(n), distance, seconds), 'service_role')
$$;
create temp table quoted as select pg_temp.quotes(10000, 1200)::jsonb q;
select is(
  (select jsonb_path_query_array(q, '$.options[*].vehicle_type') from quoted),
  '["economy", "comfort", "motorbike"]'::jsonb, 'one quote for each vehicle type, in the order of the design');
select is(
  (select jsonb_path_query_array(q, '$.options[*].fare') from quoted),
  '["80.00", "115.00", "46.00"]'::jsonb, 'fares are text with two decimals');
select is((select q ->> 'valid_seconds' from quoted), '300', 'valid for 5 minutes');
select is(
  (select count(*) from app.fare_quotes f where f.rider_id = pg_temp.id(5)
   and f.expires_at = now() + interval '5 minutes' and f.used_at is null
   and f.distance_m = 10000 and f.duration_s = 1200),
  3::bigint, 'and saved');
select is(pg_temp.quotes(0, 10), 'invalid_input', 'refuses a route without a length');
select is(pg_temp.quotes(300001, 10), 'invalid_input', 'refuses a route across the country');
select is(pg_temp.quotes(1000, 60, 7), 'account_suspended', 'a rider suspended meanwhile gets no quote');
select is(pg_temp.quotes(1000, 60, 8), 'not_a_rider', 'nor someone who is no rider');
select ok(
  pg_temp.run(5, format('api.save_quotes(%L, 30.5, 31.5, 30.6, 31.6, 1, 1)', pg_temp.id(5)))
    like 'permission denied%', 'a client cannot save a quote with its own distance');

-- T-FARE-2: using a quote. Phase 4 calls this when a rider requests a trip.
create temp table economy as
  select (q #>> '{options,0,id}') id from quoted;
create function pg_temp.use(n int, quote text) returns text language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id(n), 'role', 'authenticated',
    'session_id', '00000000-0000-4000-9000-00000000000' || n)::text, true);
  return (private.use_quote(quote::uuid)).fare::text;
exception when others then
  return sqlerrm;
end
$$;
select is(pg_temp.use(6, (select id from economy)), 'quote_not_found', 'another rider''s quote');
select is(pg_temp.use(5, gen_random_uuid()::text), 'quote_not_found', 'an invented quote');
select throws_ok(
  format('update app.fare_quotes set fare = 1 where id = %L', (select id from economy)),
  'quote_fixed', 'an altered quote');
select throws_ok(
  format('update app.fare_quotes set expires_at = now() + interval ''1 day'' where id = %L', (select id from economy)),
  'quote_fixed', 'an extended quote');
select is(pg_temp.use(5, (select id from economy)), '80.00', 'a good quote gives its saved fare');
select is(pg_temp.use(5, (select id from economy)), 'quote_used', 'only once');
select throws_ok(
  format('update app.fare_quotes set used_at = null where id = %L', (select id from economy)),
  'quote_fixed', 'and it stays used');
insert into app.fare_quotes (rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare,
  pricing_rule_id, expires_at)
select rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare, pricing_rule_id, now()
from app.fare_quotes where id::text = (select id from economy);
select is(
  pg_temp.use(5, (select id::text from app.fare_quotes where expires_at = now())),
  'quote_expired', 'not from the second it expires');
select ok(
  not has_function_privilege(r, 'private.use_quote(uuid)', 'execute'),
  r || ' cannot use a quote directly')
from unnest(array['anon', 'authenticated', 'service_role']) r;

-- New prices apply to new quotes only.
update app.pricing_rules set effective_to = now() where vehicle_type = 'economy' and effective_to is null;
insert into app.pricing_rules
  (service_area_id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min, commission_rate, effective_from)
values ('00000000-0000-4000-a000-000000000001', 'economy', 100, 0, 0, 0, 1, 0.1, now());
select is(pg_temp.quotes(10000, 1200)::jsonb #>> '{options,0,fare}', '100.00', 'a new version applies at once');
select throws_ok(
  $$delete from app.pricing_rules where id = '00000000-0000-4000-b000-000000000001'$$,
  '23503', null, 'a used price cannot be deleted');
update app.pricing_rules set effective_to = now() where effective_to is null;
select is(pg_temp.quotes(10000, 1200), 'no_prices', 'no price, no quote');

select * from finish();
rollback;
