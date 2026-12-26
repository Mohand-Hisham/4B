-- T-RLS-4: every table in app has RLS, and nothing unexpected is exposed.
-- The lists below are the approved inventory. Adding a table or an api object
-- without adding it here, with its tests, fails the build.
begin;
create extension if not exists pgtap with schema extensions;

select plan(6);

select is(
  (select coalesce(array_agg(c.relname::text order by c.relname), '{}')
   from pg_class c
   where c.relnamespace = 'app'::regnamespace and c.relkind in ('r', 'p')),
  array[]::text[],
  'app contains exactly the listed tables'
);

select is(
  (select coalesce(array_agg(p.oid::regprocedure::text order by p.oid::regprocedure::text), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace),
  array[]::text[],
  'api contains exactly the listed functions'
);

select is(
  (select coalesce(array_agg(c.relname::text order by c.relname), '{}')
   from pg_class c
   where c.relnamespace = 'api'::regnamespace and c.relkind in ('r', 'p', 'v', 'm', 'f')),
  array[]::text[],
  'api contains exactly the listed views and no tables'
);

select is(
  (select coalesce(array_agg(c.relname::text order by c.relname), '{}')
   from pg_class c
   where c.relnamespace = 'app'::regnamespace and c.relkind in ('r', 'p')
     and not c.relrowsecurity),
  array[]::text[],
  'every table in app has RLS on'
);

select is(
  (select coalesce(array_agg(c.relname::text order by c.relname), '{}')
   from pg_class c
   where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p', 'v', 'm', 'f')),
  array[]::text[],
  'public is empty'
);

select is(
  (select coalesce(array_agg(p.oid::regprocedure::text order by p.oid::regprocedure::text), '{}')
   from pg_proc p
   where p.pronamespace in ('api'::regnamespace, 'app'::regnamespace) and p.prosecdef),
  array[]::text[],
  'privileged functions live only in private'
);

select * from finish();
rollback;
