-- T-RLS-1, T-RLS-2 and T-RLS-3, run from one list of every table in app.
-- Clients have no usage on app, so RLS is the second barrier. This test opens the
-- schema inside its own transaction to prove that the second barrier holds alone.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

create temp table people (name text primary key, id uuid not null, role text);
insert into people values
  ('rider_a',     '00000000-0000-4000-8000-000000000001', null),
  ('rider_b',     '00000000-0000-4000-8000-000000000002', null),
  ('driver_a',    '00000000-0000-4000-8000-000000000003', null),
  ('driver_b',    '00000000-0000-4000-8000-000000000004', null),
  ('super_admin', '00000000-0000-4000-8000-000000000011', 'super_admin'),
  ('operations',  '00000000-0000-4000-8000-000000000012', 'operations'),
  ('support',     '00000000-0000-4000-8000-000000000013', 'support'),
  ('finance',     '00000000-0000-4000-8000-000000000014', 'finance'),
  ('revoked',     '00000000-0000-4000-8000-000000000015', 'super_admin');

insert into auth.users (id, phone, email)
select id,
       case when role is null then '20100000000' || right(id::text, 1) end,
       case when role is not null then name || '@example.test' end
from people;

insert into app.profiles (id, display_name, locale)
select id, name, 'en' from people where role is null;
insert into app.riders (user_id) select id from people where name like 'rider%';
insert into app.drivers (user_id) select id from people where name like 'driver%';
insert into app.staff (user_id, role, active)
select id, role, name <> 'revoked' from people where role is not null;
insert into app.consents (user_id, document, version)
select id, 'terms', 'test' from people where role is null;
insert into app.audit_log (staff_id, role, action, target_type, target_id)
select id, role, 'test', 'test', 'test' from people where role is not null;
insert into app.login_codes (phone_hash, code_hash, sealed_token, expires_at)
values ('\x00', 'x', '\x00', now() + interval '5 minutes');
insert into app.vehicles (driver_id, type, make_model, year, colour, plate)
select id, 'economy', 'Test car', 2020, 'White', name from people where name like 'driver%';
insert into app.driver_documents (driver_id, kind, storage_path)
select id, 'photo', id || '/photo' from people where name like 'driver%';
insert into app.rate_limits (subject, action) values ('x', 'test');
insert into app.service_areas (id, name_ar, name_en, boundary, active) values
  ('00000000-0000-4000-a000-000000000001', 'a', 'Active', 'SRID=4326;MULTIPOLYGON(((1 1, 2 1, 2 2, 1 1)))', true),
  ('00000000-0000-4000-a000-000000000002', 'c', 'Closed', 'SRID=4326;MULTIPOLYGON(((1 1, 2 1, 2 2, 1 1)))', false);
insert into app.districts (service_area_id, name_ar, name_en, centre)
values ('00000000-0000-4000-a000-000000000001', 'a', 'Test', 'SRID=4326;POINT(1 1)');
insert into app.pricing_rules (id, service_area_id, vehicle_type, base, per_km, per_min, minimum,
  waiting_per_min, commission_rate, effective_from)
values ('00000000-0000-4000-b000-000000000001', '00000000-0000-4000-a000-000000000001', 'economy',
  1, 1, 1, 1, 1, 0.1, now());
insert into app.saved_places (rider_id, kind, address, location)
select id, 'home', 'Test', 'SRID=4326;POINT(1 1)' from people where name like 'rider%';
insert into app.fare_quotes (rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare,
  pricing_rule_id, expires_at)
select id, 'economy', 'SRID=4326;POINT(1 1)', 'SRID=4326;POINT(1 2)', 1, 1, 1,
  '00000000-0000-4000-b000-000000000001', now() from people where name like 'rider%';
-- One trip for each pair of a rider and a driver.
insert into app.trips (id, rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare,
  waiting_per_min, commission_rate, pickup_area_id, destination_area_id)
select ('00000000-0000-4000-c000-00000000000' || right(id::text, 1))::uuid, id, 'economy',
  'SRID=4326;POINT(1 1)', 'SRID=4326;POINT(1 2)', 1, 1, 1, 1, 0.1,
  '00000000-0000-4000-a000-000000000001', '00000000-0000-4000-a000-000000000001'
from people where name like 'rider%';
update app.trips t set status = 'accepted', driver_id = v.driver_id, vehicle_id = v.id
from app.vehicles v where right(v.driver_id::text, 1)::int = right(t.rider_id::text, 1)::int + 2;
insert into app.trip_events (trip_id, to_status, actor_id, actor_role)
select id, 'searching', rider_id, 'rider' from app.trips;
insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
select id, driver_id, 1, 1, now() from app.trips;
insert into app.driver_presence (driver_id) select id from people where name like 'driver%';
insert into app.idempotency_keys (user_id, operation, key, request_hash, expires_at)
select id, 'test', gen_random_uuid(), '\x00', now() from people;

-- What each person must see. docs/DATABASE.md section 5 is the source.
create temp table expected (
  tbl text, owner_column text, -- or a condition, where $1 is the person
  rider text, driver text, operations text, support text, finance text, super_admin text
);
insert into expected values
  ('app_settings', null,       'none', 'none', 'all',  'all',  'all',  'all'),
  ('audit_log',    'staff_id', 'none', 'none', 'none', 'none', 'none', 'all'),
  ('consents',     'user_id',  'own',  'own',  'none', 'all',  'none', 'all'),
  ('districts',    null,       'none', 'none', 'all',  'all',  'all',  'all'),
  ('driver_documents', 'driver_id', 'none', 'own', 'all', 'none', 'none', 'all'),
  ('driver_presence', 'driver_id', 'none', 'own', 'all', 'none', 'none', 'all'),
  ('drivers',      'user_id',  'none', 'own',  'all',  'all',  'all',  'all'),
  ('fare_quotes',  'rider_id', 'own',  'none', 'none', 'all',  'none', 'all'),
  ('idempotency_keys', 'user_id', 'none', 'none', 'none', 'none', 'none', 'none'),
  ('login_codes',  null,       'none', 'none', 'none', 'none', 'none', 'none'),
  ('pricing_rules', null,      'none', 'none', 'all',  'all',  'all',  'all'),
  ('profiles',     'id',       'own',  'own',  'all',  'all',  'none', 'all'),
  ('rate_limits',  null,       'none', 'none', 'none', 'none', 'none', 'none'),
  ('riders',       'user_id',  'own',  'none', 'all',  'all',  'none', 'all'),
  ('saved_places', 'rider_id', 'own',  'none', 'none', 'none', 'none', 'none'),
  ('service_areas', null,      'none', 'none', 'all',  'all',  'all',  'all'),
  ('staff',        'user_id',  'none', 'none', 'own',  'own',  'own',  'all'),
  ('trip_events',  '$1 in (select t.rider_id from app.trips t where t.id = trip_id union select t.driver_id from app.trips t where t.id = trip_id)',
                               'own',  'own',  'all',  'all',  'none', 'all'),
  ('trip_offers',  'driver_id', 'none', 'own', 'all',  'all',  'none', 'all'),
  ('trips',        '$1 in (rider_id, driver_id)', 'own', 'own', 'all', 'all', 'all', 'all'),
  ('vehicles',     'driver_id', 'none', 'own', 'all',  'all',  'none', 'all');

select is(
  (select array_agg(tbl order by tbl) from expected),
  (select array_agg(relname::text order by relname) from pg_class
   where relnamespace = 'app'::regnamespace and relkind in ('r', 'p')),
  'every table in app is in the isolation list'
);

create function pg_temp.act_as(person text, aal text, live boolean default true)
returns void language plpgsql as $$
declare
  uid uuid := (select id from people where name = person);
  sid uuid := gen_random_uuid();
begin
  if live then
    insert into auth.sessions (id, user_id, created_at, updated_at) values (sid, uid, now(), now());
  end if;
  perform set_config('request.jwt.claims', json_build_object(
    'sub', uid, 'role', 'authenticated', 'aal', aal, 'session_id', sid)::text, true);
end
$$;

-- Reads a whole table as that person and names what came back.
create function pg_temp.sees(tbl text, owner_column text, person text, aal text, live boolean default true)
returns text language plpgsql as $$
declare
  uid uuid := (select id from people where name = person);
  own_rows text := case when owner_column not like '%$1%' then quote_ident(owner_column) || ' = $1' else owner_column end;
  total bigint; own bigint := 0; seen bigint; seen_own bigint := 0;
begin
  perform pg_temp.act_as(person, aal, live);
  execute format('select count(*) from app.%I', tbl) into total;
  if owner_column is not null then
    execute format('select count(*) from app.%I where %s', tbl, own_rows) into own using uid;
  end if;
  perform set_config('role', 'authenticated', true);
  begin
    execute format('select count(*) from app.%I', tbl) into seen;
    if owner_column is not null then
      execute format('select count(*) from app.%I where %s', tbl, own_rows) into seen_own using uid;
    end if;
  exception when insufficient_privilege then
    seen := 0;
  end;
  perform set_config('role', 'postgres', true);
  return case
    when total = 0 then 'empty table, proves nothing'
    when seen = 0 then 'none'
    when seen = total then 'all'
    when seen = own and seen_own = own then 'own'
    else format('%s of %s rows', seen, total)
  end;
end
$$;

grant usage on schema app to anon, authenticated;

-- T-RLS-1 and T-RLS-3 with MFA.
select is(
  pg_temp.sees(e.tbl, e.owner_column, p.person, 'aal2'),
  p.expected, format('%s sees %s of %s', p.person, p.expected, e.tbl)
)
from expected e, lateral (values
  ('rider_a', e.rider), ('rider_b', e.rider), ('driver_a', e.driver), ('driver_b', e.driver),
  ('operations', e.operations), ('support', e.support), ('finance', e.finance),
  ('super_admin', e.super_admin), ('revoked', 'none')
) p (person, expected);

-- T-RLS-3 without MFA: staff see nothing, riders and drivers are unaffected.
select is(
  pg_temp.sees(e.tbl, e.owner_column, p.person, 'aal1'),
  p.expected, format('%s without MFA sees %s of %s', p.person, p.expected, e.tbl)
)
from expected e, lateral (values
  ('rider_a', e.rider), ('driver_a', e.driver), ('operations', 'none'), ('support', 'none'),
  ('finance', 'none'), ('super_admin', 'none')
) p (person, expected);

-- T-AUTH-3: a token whose session was revoked reads nothing, before it expires.
select is(
  pg_temp.sees(e.tbl, e.owner_column, p.person, 'aal2', false),
  'none', format('%s with a revoked session sees none of %s', p.person, e.tbl)
)
from expected e, (values ('rider_a'), ('driver_a'), ('super_admin')) p (person);

-- T-RLS-2: no direct writes, and anon and service_role can't even read.
select ok(
  not has_table_privilege(r, format('app.%I', e.tbl),
    'insert, update, delete, truncate, references, trigger, maintain'),
  format('%s cannot write to %s', r, e.tbl)
)
from expected e, unnest(array['anon', 'authenticated', 'service_role']) r;

select ok(
  not has_any_column_privilege(r, format('app.%I', e.tbl), 'insert, update, references'),
  format('%s has no column-level write on %s', r, e.tbl)
)
from expected e, unnest(array['anon', 'authenticated', 'service_role']) r;

select ok(
  not has_table_privilege(r, format('app.%I', e.tbl), 'select'),
  format('%s cannot read %s', r, e.tbl)
)
from expected e, unnest(array['anon', 'service_role']) r;

-- Every policy names its role and only covers reading.
select is(
  (select count(*) from pg_policies
   where schemaname = 'app' and (roles <> '{authenticated}' or cmd <> 'SELECT')),
  0::bigint, 'app has only SELECT policies for authenticated'
);

-- Every foreign key in app starts an index.
select is(
  (select coalesce(array_agg(c.conrelid::regclass || '.' || c.conname), '{}')
   from pg_constraint c
   where c.contype = 'f' and c.connamespace = 'app'::regnamespace
     and not exists (select from pg_index i
       where i.indrelid = c.conrelid and i.indkey[0] = c.conkey[1])),
  array[]::text[], 'every foreign key in app has an index'
);

select * from finish();
rollback;
