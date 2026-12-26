-- The three schemas from docs/DATABASE.md section 1, closed by default.
--   api      the only schema exposed through the Data API: views and thin functions
--   app      every table, always with RLS
--   private  privileged functions and internal helpers
create schema api;
create schema app;
create schema private;

comment on schema api is 'Exposed through the Data API. Views and thin functions only.';
comment on schema app is 'All tables, with RLS. Not exposed.';
comment on schema private is 'Privileged functions and internal helpers. Not exposed.';

revoke all on schema api, app, private from public;

-- Clients may look inside api, but every object in it still needs its own grant.
-- Nobody gets usage on app or private here. Later migrations grant what they need.
grant usage on schema api to anon, authenticated, service_role;

-- Supabase grants new objects in public to the API roles by default. Remove that.
alter default privileges for role postgres in schema public
  revoke all on tables from anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  revoke all on sequences from anon, authenticated, service_role;
alter default privileges for role postgres in schema public
  revoke all on functions from anon, authenticated, service_role;

-- Postgres lets everyone execute new functions through a global default, which a
-- schema-level revoke can't remove. This covers functions in every schema.
alter default privileges for role postgres
  revoke execute on functions from public;

-- Nothing belongs in public, so clients can't create objects there either.
revoke create on schema public from public, anon, authenticated, service_role;
