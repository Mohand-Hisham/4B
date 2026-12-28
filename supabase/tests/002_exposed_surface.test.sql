-- T-RLS-4: every table in app has RLS, and nothing unexpected is exposed.
-- The lists below are the approved inventory. Adding a table or an api object
-- without adding it here, with its tests, fails the build.
begin;
create extension if not exists pgtap with schema extensions;

select plan(9);

select is(
  (select coalesce(array_agg(c.relname::text order by c.relname), '{}')
   from pg_class c
   where c.relnamespace = 'app'::regnamespace and c.relkind in ('r', 'p')),
  array['app_settings', 'audit_log', 'consents', 'districts', 'driver_documents', 'driver_presence', 'drivers',
        'fare_quotes', 'idempotency_keys', 'login_codes', 'pricing_rules', 'profiles', 'rate_limits',
        'riders', 'saved_places', 'service_areas', 'staff', 'trip_events', 'trip_offers', 'trips',
        'vehicles'],
  'app contains exactly the listed tables'
);

select is(
  (select coalesce(array_agg(p.oid::regprocedure::text order by p.oid::regprocedure::text), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace),
  array[
    'api.accept_offer(uuid,uuid)',
    'api.admin_cancel_trip(uuid,text,uuid)',
    'api.admin_complete_trip(uuid,text,uuid)',
    'api.admin_get_driver(uuid)',
    'api.admin_get_me()',
    'api.admin_list_drivers(text,integer,text)',
    'api.admin_open_document(uuid,text)',
    'api.admin_review_document(uuid,text,text)',
    'api.admin_review_driver(uuid,text,text)',
    'api.admin_review_vehicle(uuid,text,text)',
    'api.admin_save_staff(uuid,text,boolean,text)',
    'api.admin_set_driver_status(uuid,text,text)',
    'api.admin_set_rider_status(uuid,text,text)',
    'api.cancel_trip(uuid,text,uuid)',
    'api.complete_trip(uuid,text,uuid)',
    'api.delete_place(uuid)',
    'api.discard_login_code(text,text)',
    'api.driver_cancel_trip(uuid,text,uuid)',
    'api.get_account()',
    'api.get_active_trip(text)',
    'api.get_driver_setup()',
    'api.get_saved_places()',
    'api.issue_login_code(text,text,text)',
    'api.mark_arrived(uuid,text,uuid)',
    'api.points_in_area(jsonb)',
    'api.redeem_login_code(text,text)',
    'api.reject_offer(uuid)',
    'api.request_trip(uuid,text,text,uuid)',
    'api.save_account(text,text,text,text,text)',
    'api.save_document(text,text,text,date)',
    'api.save_driver_details(text,date,text)',
    'api.save_place(uuid,text,text,text,text,double precision,double precision)',
    'api.save_quotes(uuid,double precision,double precision,double precision,double precision,integer,integer)',
    'api.save_vehicle(text,text,integer,text,text)',
    'api.start_document_upload(text)',
    'api.start_place_search()',
    'api.start_quote(double precision,double precision,double precision,double precision)',
    'api.start_trip(uuid,uuid)',
    'api.submit_onboarding()'
  ],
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

-- Who may call each api function. Anything granted by accident shows up here.
select is(
  (select coalesce(array_agg(p.proname::text order by p.proname), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace
     and has_function_privilege('anon', p.oid, 'execute')),
  array['redeem_login_code'],
  'anon can call only redeem_login_code'
);

select is(
  (select coalesce(array_agg(p.proname::text order by p.proname), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace
     and has_function_privilege('service_role', p.oid, 'execute')),
  array['discard_login_code', 'issue_login_code', 'save_quotes'],
  'service_role can call only the functions that Edge Functions need'
);

select is(
  (select coalesce(array_agg(p.proname::text order by p.proname), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace
     and has_function_privilege('authenticated', p.oid, 'execute')),
  array['accept_offer', 'admin_cancel_trip', 'admin_complete_trip', 'admin_get_driver', 'admin_get_me',
        'admin_list_drivers', 'admin_open_document', 'admin_review_document', 'admin_review_driver',
        'admin_review_vehicle', 'admin_save_staff', 'admin_set_driver_status',
        'admin_set_rider_status', 'cancel_trip', 'complete_trip', 'delete_place', 'driver_cancel_trip',
        'get_account', 'get_active_trip', 'get_driver_setup', 'get_saved_places', 'mark_arrived',
        'points_in_area', 'reject_offer', 'request_trip', 'save_account', 'save_document',
        'save_driver_details', 'save_place', 'save_vehicle', 'start_document_upload',
        'start_place_search', 'start_quote', 'start_trip', 'submit_onboarding'],
  'authenticated can call exactly the listed functions'
);

select * from finish();
rollback;
