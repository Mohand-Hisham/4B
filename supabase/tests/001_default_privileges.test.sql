-- New objects must start with no client access in any of our schemas.
begin;
create extension if not exists pgtap with schema extensions;

select plan(65);

select has_schema('api');
select has_schema('app');
select has_schema('private');

-- Schema access: api is the only one of the three that clients can look inside.
select ok(
  has_schema_privilege(r, s, 'usage') = (s = 'api'),
  format('%s: usage on %s is %s', r, s, s = 'api')
)
from unnest(array['anon', 'authenticated', 'service_role']) r,
     unnest(array['api', 'app', 'private']) s;

select ok(
  not has_schema_privilege(r, s, 'create'),
  format('%s cannot create objects in %s', r, s)
)
from unnest(array['anon', 'authenticated', 'service_role']) r,
     unnest(array['api', 'app', 'private', 'public']) s;

-- Create one object of each kind as postgres, the role that runs migrations.
select is(current_user::text, 'postgres', 'tests run as the migration role');

do $$
declare
  s text;
begin
  foreach s in array array['api', 'app', 'private', 'public'] loop
    execute format('create table %I.probe_table (id int)', s);
    execute format('create sequence %I.probe_sequence', s);
    execute format(
      'create function %I.probe_function() returns int language sql set search_path = '''' as ''select 1''', s);
  end loop;
end
$$;

-- With several privileges listed, these functions return true if any one is held.
select ok(
  not has_table_privilege(
    r, format('%I.probe_table', s),
    'select, insert, update, delete, truncate, references, trigger, maintain'),
  format('%s has no privilege on a new table in %s', r, s)
)
from unnest(array['anon', 'authenticated', 'service_role']) r,
     unnest(array['api', 'app', 'private', 'public']) s;

select ok(
  not has_sequence_privilege(r, format('%I.probe_sequence', s), 'usage, select, update'),
  format('%s has no privilege on a new sequence in %s', r, s)
)
from unnest(array['anon', 'authenticated', 'service_role']) r,
     unnest(array['api', 'app', 'private', 'public']) s;

select ok(
  not has_function_privilege(r, format('%I.probe_function()', s), 'execute'),
  format('%s cannot execute a new function in %s', r, s)
)
from unnest(array['anon', 'authenticated', 'service_role']) r,
     unnest(array['api', 'app', 'private', 'public']) s;

-- The same checks through a real role switch, not only through the catalogue.
set local role anon;
select throws_ok(
  'select * from public.probe_table', '42501', null, 'anon is refused by a new public table');
select throws_ok(
  'select * from app.probe_table', '42501', null, 'anon is refused by the app schema');
reset role;

set local role authenticated;
select throws_ok(
  'select api.probe_function()', '42501', null, 'authenticated is refused by a new api function');
select throws_ok(
  'select private.probe_function()', '42501', null, 'authenticated is refused by the private schema');
reset role;

select * from finish();
rollback;
