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
  array['app_settings', 'audit_log', 'consents', 'driver_documents', 'drivers', 'login_codes',
        'profiles', 'rate_limits', 'riders', 'staff', 'vehicles'],
  'app contains exactly the listed tables'
);

select is(
  (select coalesce(array_agg(p.oid::regprocedure::text order by p.oid::regprocedure::text), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace),
  array[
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
    'api.discard_login_code(text,text)',
    'api.get_account()',
    'api.get_driver_setup()',
    'api.issue_login_code(text,text,text)',
    'api.redeem_login_code(text,text)',
    'api.save_account(text,text,text,text,text)',
    'api.save_document(text,text,text,date)',
    'api.save_driver_details(text,date,text)',
    'api.save_vehicle(text,text,integer,text,text)',
    'api.start_document_upload(text)',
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
  array['discard_login_code', 'issue_login_code'],
  'service_role can call only the two send-otp functions'
);

select is(
  (select coalesce(array_agg(p.proname::text order by p.proname), '{}')
   from pg_proc p
   where p.pronamespace = 'api'::regnamespace
     and has_function_privilege('authenticated', p.oid, 'execute')),
  array['admin_get_driver', 'admin_get_me', 'admin_list_drivers', 'admin_open_document',
        'admin_review_document', 'admin_review_driver', 'admin_review_vehicle', 'admin_save_staff',
        'admin_set_driver_status', 'admin_set_rider_status', 'get_account', 'get_driver_setup',
        'save_account', 'save_document', 'save_driver_details', 'save_vehicle',
        'start_document_upload', 'submit_onboarding'],
  'authenticated can call exactly the listed functions'
);

select * from finish();
rollback;
