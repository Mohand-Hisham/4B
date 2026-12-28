-- DRV-4: the addresses of a trip, its districts, and who sees which of them.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

-- 5 is a rider, 10 a driver.
create function pg_temp.id(n int) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid
$$;
insert into auth.users (id, phone) values (pg_temp.id(5), '201000000005'), (pg_temp.id(10), '201000000010');
insert into auth.sessions (id, user_id) values (pg_temp.id(5), pg_temp.id(5)), (pg_temp.id(10), pg_temp.id(10));
insert into app.profiles (id, display_name, locale) values (pg_temp.id(5), 'Nour', 'en'), (pg_temp.id(10), 'Karim', 'en');
insert into app.riders (user_id) values (pg_temp.id(5));
insert into app.drivers (user_id, status) values (pg_temp.id(10), 'approved');
insert into app.vehicles (id, driver_id, type, make_model, year, colour, plate, status)
values (pg_temp.id(10), pg_temp.id(10), 'economy', 'Test car', 2020, 'White', 'test', 'approved');
insert into app.driver_documents (driver_id, vehicle_id, kind, storage_path, back_storage_path, issued_on, expires_on, status)
select pg_temp.id(10), case when k = 'vehicle_licence' then pg_temp.id(10) end, k, k,
  case when k in ('national_id', 'driving_licence', 'vehicle_licence') then 'back/' || k end,
  case when k = 'criminal_record' then private.today() end,
  case when k <> 'photo' then private.today() + 60 end, 'approved'
from unnest(array['national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo']) k;
insert into app.driver_presence (driver_id, is_online, location) values (pg_temp.id(10), true, 'SRID=4326;POINT(11.5 10.501)');

create function pg_temp.run(n int, expression text) returns text language plpgsql as $$
declare
  result text;
begin
  perform set_config('request.jwt.claims', json_build_object('sub', pg_temp.id(n),
    'role', 'authenticated', 'aal', 'aal1', 'session_id', pg_temp.id(n))::text, true);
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

-- Two areas side by side. Each district is named after its centre.
insert into app.service_areas (id, name_ar, name_en, boundary, active) values
  ('00000000-0000-4000-a000-000000000001', 'مربع', 'Square', 'SRID=4326;MULTIPOLYGON(((11 10, 12 10, 12 11, 11 11, 11 10)))', true),
  ('00000000-0000-4000-a000-000000000002', 'تاني', 'Other', 'SRID=4326;MULTIPOLYGON(((12 10, 13 10, 13 11, 12 11, 12 10)))', true);
insert into app.districts (id, service_area_id, name_ar, name_en, centre) values
  ('00000000-0000-4000-d000-000000000001', '00000000-0000-4000-a000-000000000001', 'أ', 'A', 'SRID=4326;POINT(11.50 10.50)'),
  ('00000000-0000-4000-d000-000000000002', '00000000-0000-4000-a000-000000000001', 'ب', 'B', 'SRID=4326;POINT(11.56 10.50)'),
  ('00000000-0000-4000-d000-000000000003', '00000000-0000-4000-a000-000000000002', 'ج', 'C', 'SRID=4326;POINT(12.001 10.90)');

create function pg_temp.district(lon float8, lat float8) returns text language sql as $$
  select name_en from app.districts where id = private.district_at(
    '00000000-0000-4000-a000-000000000001', private.make_point(lat, lon))
$$;
select is(pg_temp.district(11.50, 10.50), 'A', 'the centre of a district');
select is(pg_temp.district(11.529, 10.50), 'A', 'the nearest centre wins');
select is(pg_temp.district(11.531, 10.50), 'B', 'on either side of the middle');
select is(pg_temp.district(11.50, 10.572), 'A', 'just under 8 km away');
select is(pg_temp.district(11.50, 10.573), null, 'further than 8 km is no district');
select is(pg_temp.district(11.999, 10.90), null, 'a district of another area doesn''t count');
select throws_ok($$insert into app.districts (service_area_id, name_ar, name_en, centre)
  values ('00000000-0000-4000-a000-000000000001', 'أ', 'A', 'SRID=4326;POINT(11.6 10.6)')$$,
  '23505', null, 'a name appears once in an area');

insert into app.pricing_rules
  (id, service_area_id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min, commission_rate, effective_from)
values ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-a000-000000000001',
  'economy', 15, 5, 0.75, 30, 1, 0.1, now() - interval '1 day');
create function pg_temp.request(from_address text, to_address text, lon float8 default 11.56, lat float8 default 10.51)
returns text language plpgsql as $$
declare
  quote uuid;
begin
  delete from app.rate_limits;
  insert into app.fare_quotes (rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare, pricing_rule_id, expires_at)
  values (pg_temp.id(5), 'economy', 'SRID=4326;POINT(11.5 10.5)', private.make_point(lat, lon), 9000, 1200, 85,
    '00000000-0000-4000-b000-000000000001', now() + interval '5 minutes') returning id into quote;
  return pg_temp.run(5, format('api.request_trip(%L, %L, %L, %L)', quote, from_address, to_address, gen_random_uuid()));
end
$$;
create function pg_temp.finish() returns void language sql as $$
  update app.trips set status = 'cancelled', cancelled_by = 'admin', cancelled_at = now()
  where status in ('searching', 'accepted');
  update app.trip_offers set status = 'superseded' where status = 'pending';
$$;

select is(pg_temp.request(bad, 'Cairo Tower'), 'invalid_input', format('refuses the pickup %L', left(bad, 12)))
from unnest(array['', ' ', '12345', repeat('a', 301), E'12\u202eRoad']) bad;
select is(pg_temp.request('Road 9', ''), 'invalid_input', 'and an empty destination');
select is((select count(*) from app.trips), 0::bigint, 'without making a trip');

select is(pg_temp.request('  12 Road 9,   Maadi ', 'برج القاهرة، الزمالك')::jsonb ->> 'status', 'searching', 'a trip with addresses');
select is((select concat_ws(' | ', pickup_address, destination_address) from app.trips),
  '12 Road 9, Maadi | برج القاهرة، الزمالك', 'they are tidied and kept');
select is(
  (select array[p.name_en, d.name_en] from app.trips t
   join app.districts p on p.id = t.pickup_district_id join app.districts d on d.id = t.destination_district_id),
  '{A,B}', 'with a district at each end');

-- What the driver is told before accepting.
create temp table offer as select pg_temp.run(10, $$api.get_active_trip('driver') -> 'offer'$$)::jsonb as o;
select is((select o -> 'destination_area' from offer), '{"ar": "ب", "en": "B"}'::jsonb, 'an offer names the district');
select is(
  (select array_agg(k order by k) from offer, jsonb_object_keys(o) k),
  array['commission_rate', 'destination_area', 'distance_m', 'driver_net', 'fare', 'id', 'pickup_distance_m',
    'seconds_left', 'vehicle_type'],
  'DRV-4: and nothing that says where the pickup is, except how far');
select ok((select o::text !~ 'Road|Maadi|القاهرة|10\.5|11\.5' from offer), 'not in any other field either');
select ok(not exists (select from app.idempotency_keys where response::text ~ 'Road|القاهرة'), 'saved answers have no address');

select pg_temp.run(10, format('api.accept_offer(%L, %L)', (select o ->> 'id' from offer), gen_random_uuid()));
select is(pg_temp.run(n, format('api.get_active_trip(%L) #>> ''{trip,%s,address}''', app, field)), address,
  format('the %s sees the %s of an accepted trip', app, field))
from (values (5, 'rider'), (10, 'driver')) p (n, app),
  (values ('pickup', '12 Road 9, Maadi'), ('destination', 'برج القاهرة، الزمالك')) a (field, address);

select pg_temp.finish();
select is(pg_temp.request(null, null, 11.5, 10.9)::jsonb ->> 'status', 'searching', 'a pin without an address, far from any district');
select is(pg_temp.run(5, $$api.get_active_trip('rider') #> '{trip,pickup,address}'$$), 'null', 'has no address');
select is(pg_temp.run(10, $$api.get_active_trip('driver') #> '{offer,destination_area}'$$)::jsonb,
  '{"ar": "مربع", "en": "Square"}'::jsonb, 'and its offer names the whole area');

select * from finish();
rollback;
