-- DRV-1, DRV-2, ADM-1, T-DOC-1 and T-DOC-2: driver setup, review and expiry in the database.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

-- 1 super admin, 2 operations, 3 support, 4 finance, 5 driver, 6 other driver, 7 rider.
insert into auth.users (id, phone, email)
select ('00000000-0000-4000-8000-00000000000' || n)::uuid,
       case when n > 4 then '20100000000' || n end,
       case when n <= 4 then n || '@example.test' end
from generate_series(1, 7) n;
insert into auth.sessions (id, user_id)
select ('00000000-0000-4000-9000-00000000000' || n)::uuid,
       ('00000000-0000-4000-8000-00000000000' || n)::uuid
from generate_series(1, 7) n;
insert into app.staff (user_id, role)
select ('00000000-0000-4000-8000-00000000000' || n)::uuid, role
from (values (1, 'super_admin'), (2, 'operations'), (3, 'support'), (4, 'finance')) s (n, role);
insert into app.profiles (id, display_name, locale)
select ('00000000-0000-4000-8000-00000000000' || n)::uuid, 'Person ' || n, 'en'
from generate_series(5, 7) n;
insert into app.drivers (user_id) values
  ('00000000-0000-4000-8000-000000000005'), ('00000000-0000-4000-8000-000000000006');
insert into app.riders (user_id) values ('00000000-0000-4000-8000-000000000007');

create function pg_temp.id(n int) returns uuid language sql as $$
  select ('00000000-0000-4000-8000-00000000000' || n)::uuid
$$;
-- Runs one expression as that person and keeps its effects. Returns the result, or the error.
create function pg_temp.run(n int, expression text, aal text default 'aal2') returns text
language plpgsql as $$
declare
  result text;
begin
  perform set_config('request.jwt.claims', json_build_object(
    'sub', pg_temp.id(n), 'role', 'authenticated', 'aal', aal,
    'session_id', '00000000-0000-4000-9000-00000000000' || n)::text, true);
  perform set_config('role', 'authenticated', true);
  begin
    execute 'select ' || expression into result;
  exception when others then
    result := sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  -- A function that returns nothing.
  return coalesce(result, 'ok');
end
$$;
create function pg_temp.setup(n int) returns jsonb language sql as $$
  select pg_temp.run(n, 'api.get_driver_setup()')::jsonb
$$;
create function pg_temp.document(n int, kind text) returns jsonb language sql as $$
  select d from jsonb_array_elements(pg_temp.setup(n) -> 'documents') d where d ->> 'kind' = kind
$$;
create function pg_temp.document_id(n int, k text, s text) returns uuid language sql as $$
  select id from app.driver_documents where driver_id = pg_temp.id(n) and kind = k and status = s
$$;
-- Asks for a path and puts a file there, as the signed link does.
create function pg_temp.upload(n int, kind text) returns text language plpgsql as $$
declare
  target jsonb := pg_temp.run(n, format('api.start_document_upload(%L)', kind))::jsonb;
begin
  insert into storage.objects (bucket_id, name) values (target ->> 'bucket', target ->> 'path');
  return target ->> 'path';
end
$$;
create function pg_temp.save(n int, kind text, date date) returns text language plpgsql as $$
declare
  front text := pg_temp.upload(n, kind);
  back text := case when kind in ('national_id', 'driving_licence', 'vehicle_licence')
    then pg_temp.upload(n, kind) end;
  result text;
begin
  result := pg_temp.run(n, format('api.save_document(%L, %L, %L, %L)', kind, front, back, date));
  return case when result like '{%' then 'ok' else result end;
end
$$;
create function pg_temp.save_all(n int) returns text language sql as $$
  select string_agg(distinct pg_temp.save(n, kind, date), ',')
  from (values ('national_id', private.today() + 900), ('driving_licence', private.today() + 800),
    ('vehicle_licence', private.today() + 700), ('criminal_record', private.today() - 5),
    ('photo', null)) d (kind, date)
$$;
create function pg_temp.review_all(n int) returns text language sql as $$
  select string_agg(distinct pg_temp.run(2,
    format('api.admin_review_document(%L, %L, null)', id, 'approved')), ',')
  from (select id from app.driver_documents where driver_id = pg_temp.id(n) and status = 'pending') d
$$;
create function pg_temp.vehicle_id(n int) returns uuid language sql as $$
  select id from app.vehicles where driver_id = pg_temp.id(n) and status <> 'replaced'
$$;
create function pg_temp.blockers(n int) returns jsonb language sql as $$
  select pg_temp.setup(n) -> 'online_blockers'
$$;

-- Dates -----------------------------------------------------------------------
select is(private.today(), (now() at time zone 'Africa/Cairo')::date, 'days follow Cairo, not UTC');

-- A new driver ----------------------------------------------------------------
select is(pg_temp.setup(5) ->> 'status', 'draft', 'starts as a draft');
select is(pg_temp.setup(5) -> 'details', 'null'::jsonb, 'has no details');
select is(pg_temp.setup(5) -> 'vehicle', 'null'::jsonb, 'has no vehicle');
select is((select jsonb_agg(d ->> 'kind') from jsonb_array_elements(pg_temp.setup(5) -> 'documents') d
           where d ->> 'state' = 'missing'),
  '["national_id", "driving_licence", "vehicle_licence", "criminal_record", "photo"]'::jsonb,
  'all five documents are missing, in order');
select is(pg_temp.setup(5) -> 'ready_to_submit', 'false'::jsonb, 'is not ready');
select is(pg_temp.run(5, 'api.submit_onboarding()'), 'setup_incomplete', 'cannot send an empty application');
select is(pg_temp.run(7, 'api.get_driver_setup()'), 'not_a_driver', 'a rider has no driver setup');

-- Details ---------------------------------------------------------------------
select is(pg_temp.run(5, format('api.save_driver_details(%L, %L, %L)', name, birth, area)), expected, why)
from (values
  ('Karim', '1994-03-14', 'maadi', 'invalid_name', 'one word is not a full name'),
  ('Karim ' || chr(8238) || 'Ali', '1994-03-14', 'maadi', 'invalid_name', 'hidden characters are refused'),
  (null, '1994-03-14', 'maadi', 'invalid_name', 'the name is required'),
  ('Karim Mostafa Ali', (private.today() - interval '21 years' + interval '1 day')::date::text, 'maadi',
    'too_young', '21 tomorrow is too young'),
  ('Karim Mostafa Ali', '1890-01-01', 'maadi', 'invalid_date', 'an impossible birth date'),
  ('Karim Mostafa Ali', null, 'maadi', 'invalid_date', 'the birth date is required'),
  ('Karim Mostafa Ali', '1994-03-14', 'atlantis', 'invalid_input', 'an unknown area'),
  ('Karim Mostafa Ali', '1994-03-14', null, 'invalid_input', 'the area is required')
) c (name, birth, area, expected, why);
select ok(pg_temp.run(5, format('api.save_driver_details(%L, %L, %L)', '  Karim   Mostafa Ali ',
  (private.today() - interval '21 years')::date, 'maadi'))::jsonb is not null, '21 today is old enough');
select is(pg_temp.setup(5) #>> '{details,full_name}', 'Karim Mostafa Ali', 'spaces in the name are tidied');

-- Vehicle ---------------------------------------------------------------------
select is(pg_temp.save(5, 'vehicle_licence', private.today() + 10), 'vehicle_required',
  'the vehicle licence needs a vehicle first');
select is(pg_temp.run(5, format('api.save_vehicle(%L, %L, %s, %L, %L)', type, model, year, colour, plate)),
  expected, why)
from (values
  ('tuktuk', 'Toyota Corolla', 2019, 'White', 'س ن ق 4826', 'invalid_input', 'an unknown type'),
  ('economy', ' ', 2019, 'White', 'س ن ق 4826', 'invalid_input', 'no model'),
  ('economy', 'Toyota Corolla', 1950, 'White', 'س ن ق 4826', 'invalid_year', 'too old'),
  ('economy', 'Toyota Corolla', 2100, 'White', 'س ن ق 4826', 'invalid_year', 'from the future'),
  ('economy', 'Toyota Corolla', 2019, '', 'س ن ق 4826', 'invalid_input', 'no colour'),
  ('economy', 'Toyota Corolla', 2019, 'White', '4826', 'invalid_plate', 'a plate without letters'),
  ('economy', 'Toyota Corolla', 2019, 'White', 'س ن ق', 'invalid_plate', 'a plate without numbers'),
  ('economy', 'Toyota Corolla', 2019, 'White', 'ABC 123', 'invalid_plate', 'a plate with Latin letters'),
  ('economy', 'Toyota Corolla', 2019, 'White', 'س4ن8', 'invalid_plate', 'mixed letters and numbers')
) c (type, model, year, colour, plate, expected, why);
select is(private.tidy_plate(plate), 'س ن ق 4826', format('reads %s', plate))
from unnest(array['س ن ق 4826', 'سنق4826', '4826 سنق', 'س ن ق ٤٨٢٦', ' س-ن-ق  4826 ']) plate;
select is(private.tidy_plate('أهى 12'), private.tidy_plate('ا ه ي 12'), 'letter variants are one plate');
select ok(pg_temp.run(5, 'api.save_vehicle(''economy'', ''Toyota Corolla'', 2019, ''White'', ''سنق ٤٨٢٦'')')
  ::jsonb is not null, 'saves a vehicle');
select is(pg_temp.setup(5) -> 'vehicle', '{"type": "economy", "make_model": "Toyota Corolla", "year": 2019,
  "colour": "White", "plate": "س ن ق 4826", "status": "pending", "reject_reason": null}'::jsonb,
  'reads the vehicle back');

-- Upload paths ----------------------------------------------------------------
select matches(pg_temp.run(5, 'api.start_document_upload(''photo'')')::jsonb ->> 'path',
  '^00000000-0000-4000-8000-000000000005/[0-9a-f-]{36}$', 'the path starts with the driver''s id');
select is(pg_temp.run(5, format('api.start_document_upload(%L)', kind))::jsonb ->> 'bucket', bucket,
  format('%s goes to %s', kind, bucket))
from (values ('photo', 'profile-photos'), ('national_id', 'driver-documents'),
  ('criminal_record', 'driver-documents')) b (kind, bucket);
select is(pg_temp.run(5, 'api.start_document_upload(''passport'')'), 'invalid_input', 'an unknown document');
select is(pg_temp.run(7, 'api.start_document_upload(''photo'')'), 'not_a_driver', 'riders cannot upload');

-- Saving documents ------------------------------------------------------------
create temp table paths as select
  pg_temp.upload(5, 'national_id') as front, pg_temp.upload(5, 'national_id') as back,
  pg_temp.upload(6, 'national_id') as foreign_file, pg_temp.upload(5, 'photo') as photo;
select is(pg_temp.run(5, format('api.save_document(%L, %L, %L, %L)', kind, f, b, date)), expected, why)
from paths, lateral (values
  ('national_id', front, foreign_file, private.today() + 9, 'file_missing', 'another driver''s file'),
  ('national_id', front, '00000000-0000-4000-8000-000000000005/x', private.today() + 9, 'file_missing',
    'a file that was never uploaded'),
  ('national_id', front, photo, private.today() + 9, 'file_missing', 'a file from the wrong bucket'),
  ('national_id', front, null, private.today() + 9, 'file_missing', 'no back side'),
  ('national_id', front, front, private.today() + 9, 'file_missing', 'the same file twice'),
  ('national_id', null, back, private.today() + 9, 'file_missing', 'no front side'),
  ('criminal_record', front, back, private.today() - 9, 'file_missing', 'a back side that is not asked for'),
  ('national_id', front, back, null, 'invalid_date', 'no expiry date'),
  ('national_id', front, back, private.today() - 1, 'document_expired', 'already expired'),
  ('national_id', front, back, private.today() + 9000, 'invalid_date', 'an expiry date too far away'),
  ('criminal_record', front, null, private.today() + 1, 'invalid_date', 'issued in the future'),
  ('criminal_record', front, null, (private.today() - interval '3 months' - interval '1 day')::date,
    'document_expired', 'issued more than 3 months ago'),
  ('photo', photo, null, private.today() + 9, 'invalid_date', 'a photo has no date'),
  ('passport', front, back, private.today() + 9, 'invalid_input', 'an unknown document')
) c (kind, f, b, date, expected, why);
select is(pg_temp.run(5, format('api.save_document(''national_id'', %L, %L, %L)', front, back,
  private.today() + 900))::jsonb ->> 'status', 'draft', 'saves the national ID') from paths;
select is(pg_temp.run(5, format('api.save_document(''national_id'', %L, %L, %L)', front, back,
  private.today() + 900))::jsonb ->> 'status', 'draft', 'the same request again is safe') from paths;
select is((select count(*) from app.driver_documents where driver_id = pg_temp.id(5)), 1::bigint,
  'and stores one document');
select is(pg_temp.run(5, format('api.save_document(''national_id'', %L, %L, %L)', front, back,
  private.today() + 901)), 'file_missing', 'the same files with another date are not mistaken for a repeat') from paths;
select is(pg_temp.run(5, format('api.save_document(''driving_licence'', %L, %L, %L)', front, back,
  private.today() + 900)), 'file_missing', 'one file cannot serve two documents') from paths;
select is(pg_temp.save_all(5), 'ok', 'saves all five');
select is(pg_temp.document(5, 'criminal_record') ->> 'expires_on',
  (private.today() - 5 + interval '3 months')::date::text, 'the criminal record lasts 3 months from its issue date');
select is(pg_temp.document(5, 'national_id') ->> 'state', 'pending', 'a saved document waits for review');
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''approved'', null)',
  pg_temp.document_id(5, 'national_id', 'pending'))), 'invalid_state', 'staff cannot review a draft');
select is(pg_temp.run(2, format('api.admin_get_driver(%L)', pg_temp.id(5))), 'invalid_target',
  'staff cannot read an application that was never sent');
select is(pg_temp.run(2, format('api.admin_open_document(%L, ''front'')', pg_temp.document_id(5, 'national_id', 'pending'))),
  'invalid_target', 'or open its documents');

-- Sending the application -----------------------------------------------------
select is(pg_temp.setup(5) -> 'ready_to_submit', 'true'::jsonb, 'is ready');
select is(pg_temp.run(5, 'api.submit_onboarding()')::jsonb ->> 'status', 'submitted', 'sends the application');
select is(pg_temp.run(5, 'api.submit_onboarding()')::jsonb ->> 'status', 'submitted', 'sending twice is safe');
select is(pg_temp.run(5, 'api.save_driver_details(''Other Name'', ''1994-03-14'', ''maadi'')'), 'invalid_state',
  'details are locked while staff check them');
select is(pg_temp.blockers(5), '["not_approved", "vehicle_not_approved", "document_missing"]'::jsonb,
  'T-DOC-2: an unapproved driver cannot go online');

-- Who may review --------------------------------------------------------------
select is(pg_temp.run(n, statement, aal), expected, format('person %s at %s: %s', n, aal, left(statement, 40)))
from (values
  ('api.admin_list_drivers(''review'', 1, null)'),
  (format('api.admin_get_driver(%L)', pg_temp.id(5))),
  (format('api.admin_review_driver(%L, ''rejected'', ''x'')', pg_temp.id(5))),
  (format('api.admin_review_vehicle(%L, ''rejected'', ''x'')', pg_temp.vehicle_id(5))),
  (format('api.admin_review_document(%L, ''rejected'', ''x'')', pg_temp.document_id(5, 'photo', 'pending'))),
  (format('api.admin_open_document(%L, ''front'')', pg_temp.document_id(5, 'photo', 'pending')))
) s (statement),
lateral (values (3, 'aal2', 'not_allowed'), (4, 'aal2', 'not_allowed'), (5, 'aal1', 'not_allowed'),
  (6, 'aal1', 'not_allowed'), (1, 'aal1', 'mfa_required'), (2, 'aal1', 'mfa_required')) p (n, aal, expected);

-- What staff see --------------------------------------------------------------
select is(pg_temp.run(2, 'api.admin_list_drivers(''review'', 1, null)')::jsonb #>> '{drivers,0,full_name}',
  'Karim Mostafa Ali', 'the application is in the review list');
select is(pg_temp.run(2, 'api.admin_list_drivers(''review'', 1, null)')::jsonb -> 'total', '1'::jsonb,
  'drafts are not in the review list');
select is(pg_temp.run(2, 'api.admin_list_drivers(''everything'', 1, null)'), 'invalid_input', 'an unknown list');
select is(pg_temp.run(2, 'api.admin_list_drivers(''review'', 0, null)'), 'invalid_input', 'an invalid page');
select is(pg_temp.run(2, format('api.admin_list_drivers(''rejected'', 1, %L)', search))::jsonb -> 'total', to_jsonb(total),
  format('ADM-1: searching for %L', search))
from (values ('mostafa', 1), ('  KARIM   Mostafa ', 1), ((select display_name from app.profiles where id = pg_temp.id(5)), 1),
  ('Nobody Here', 0), ('%', 0), ('_', 0), ('   ', 0)) s (search, total);
select is(pg_temp.run(2, 'api.admin_list_drivers(''review'', 1, ''mostafa'')')::jsonb #>> '{drivers,0,display_name}',
  (select display_name from app.profiles where id = pg_temp.id(5)), 'the list shows the name in the app too');
select is(pg_temp.run(2, format('api.admin_list_drivers(''review'', 1, %L)', repeat('a', 101))), 'invalid_input',
  'a search that is too long');
select is(pg_temp.run(2, format('api.admin_list_drivers(''review'', 1, %L)', display_name))::jsonb -> 'total', '0'::jsonb,
  'a search does not find an application that was never sent')
from app.profiles where id = pg_temp.id(6);
select is(pg_temp.run(2, format('api.admin_get_driver(%L)', pg_temp.id(5)))::jsonb -> 'can_approve',
  'false'::jsonb, 'cannot approve before the parts are reviewed');
select is(pg_temp.run(2, format('api.admin_get_driver(%L)', pg_temp.id(7))), 'invalid_target', 'a rider is not a driver');
select ok(not (pg_temp.run(2, format('api.admin_get_driver(%L)', pg_temp.id(5))) ~ 'path|phone'),
  'staff get no storage path and no phone number');
select is((select count(*) from app.audit_log where action = 'driver.view'), 2::bigint, 'each view is logged');
select is(pg_temp.run(2, format('api.admin_open_document(%L, ''back'')', pg_temp.document_id(5, 'national_id', 'pending')))
  ::jsonb ->> 'path', (select back_storage_path from app.driver_documents
  where id = pg_temp.document_id(5, 'national_id', 'pending')), 'opens the back side');
select is(pg_temp.run(2, format('api.admin_open_document(%L, ''back'')', pg_temp.document_id(5, 'photo', 'pending'))),
  'invalid_target', 'a photo has no back side');
select is(pg_temp.run(2, format('api.admin_open_document(%L, ''side'')', pg_temp.document_id(5, 'photo', 'pending'))),
  'invalid_target', 'an unknown side');
select is((select array_agg(target_id || ' ' || (after ->> 'side')) from app.audit_log where action = 'document.open'),
  array[pg_temp.document_id(5, 'national_id', 'pending') || ' back'], 'opening a document is logged once');

-- Reviewing -------------------------------------------------------------------
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''approved'', null)', pg_temp.id(5))),
  'review_incomplete', 'every part comes first');
select is(pg_temp.run(2, format('api.admin_review_document(%L, %L, %L)', pg_temp.document_id(5, 'photo', 'pending'),
  decision, reason)), expected, why)
from (values ('rejected', ' ', 'reason_required', 'a rejection needs a reason'),
  ('rejected', E'\n\t\r ', 'reason_required', 'line breaks and tabs are not a reason'),
  ('maybe', 'x', 'invalid_input', 'an unknown decision'),
  (null, 'x', 'invalid_input', 'no decision')) c (decision, reason, expected, why);
create temp table blurry as select pg_temp.document_id(5, 'vehicle_licence', 'pending') as id;
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''rejected'', ''Photo is blurry'')', id)), 'ok',
  'rejects a document') from blurry;
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''approved'', null)', id)), 'already_reviewed',
  'a decision on a document is final') from blurry;
select is(pg_temp.document(5, 'vehicle_licence') - 'changed_on' - 'days_left' - 'expires_on',
  '{"kind": "vehicle_licence", "state": "rejected", "reject_reason": "Photo is blurry"}'::jsonb,
  'the driver sees why');
select is(pg_temp.review_all(5), 'ok', 'approves the rest');
select is(pg_temp.run(2, 'api.admin_list_drivers(''waiting'', 1, null)')::jsonb -> 'total', '0'::jsonb,
  'staff still have the vehicle to review');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''approved'', null)', pg_temp.vehicle_id(5))), 'ok',
  'approves the vehicle');
select is(pg_temp.run(2, 'api.admin_list_drivers(''waiting'', 1, null)')::jsonb -> 'total', '1'::jsonb,
  'then it waits for the driver');
select is(pg_temp.save(5, 'vehicle_licence', private.today() + 700), 'ok', 'the driver sends it again');
select is(pg_temp.review_all(5), 'ok', 'approves the new one');
select is(pg_temp.run(2, format('api.admin_open_document(%L, ''front'')', id)), 'invalid_target',
  'staff cannot open a replaced document') from blurry;
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''approved'', null)', pg_temp.id(5))), 'ok', 'approves the driver');
select is(pg_temp.setup(5) ->> 'status', 'approved', 'the driver is approved');
select is(pg_temp.blockers(5), '[]'::jsonb, 'nothing blocks going online');
select is((select photo_path from app.profiles where id = pg_temp.id(5)),
  (select storage_path from app.driver_documents where id = pg_temp.document_id(5, 'photo', 'approved')),
  'the approved photo becomes the profile photo');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''rejected'', ''x'')', pg_temp.id(5))), 'invalid_state',
  'an approved driver is suspended, not rejected');
select is((select row(role, before ->> 'status', after ->> 'status')::text from app.audit_log
  where action = 'driver.review'), '(operations,submitted,approved)', 'the decision is in the audit log');

-- Expiry ----------------------------------------------------------------------
create function pg_temp.expire(k text, d int) returns void language sql as $$
  update app.driver_documents set expires_on = private.today() + d
  where driver_id = pg_temp.id(5) and kind = k and status = 'approved'
$$;
select pg_temp.expire('driving_licence', 31);
select is(pg_temp.document(5, 'driving_licence') ->> 'state', 'approved', '31 days left: no warning');
select pg_temp.expire('driving_licence', 30);
select is(pg_temp.document(5, 'driving_licence') ->> 'state', 'expiring', '30 days left: a warning');
select is(pg_temp.document(5, 'driving_licence') -> 'days_left', '30'::jsonb, 'with the days left');
select pg_temp.expire('driving_licence', 0);
select is(pg_temp.blockers(5), '[]'::jsonb, 'a document is valid on its last day');
select pg_temp.expire('driving_licence', -1);
select is(pg_temp.document(5, 'driving_licence') ->> 'state', 'expired', 'the next day it has expired');
select is(pg_temp.blockers(5), '["document_expired"]'::jsonb, 'T-DOC-2: an expired document blocks going online');
select is(pg_temp.save(5, 'driving_licence', private.today() + 800), 'ok', 'an approved driver can replace it');
select is(pg_temp.blockers(5), '["document_expired"]'::jsonb, 'an unreviewed replacement does not count');
select is(pg_temp.run(2, 'api.admin_list_drivers(''review'', 1, null)')::jsonb -> 'total', '1'::jsonb,
  'a replacement is back in the review list');
select is(pg_temp.review_all(5), 'ok', 'approves the replacement');
select is(pg_temp.blockers(5), '[]'::jsonb, 'the replacement counts now');
select is((select count(*) from app.driver_documents where driver_id = pg_temp.id(5) and kind = 'driving_licence'
  and status = 'approved'), 1::bigint, 'only one version is approved');
-- A rejected replacement leaves the valid document in place.
select is(pg_temp.save(5, 'national_id', private.today() + 100), 'ok', 'sends a new national ID early');
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''rejected'', ''Glare'')',
  pg_temp.document_id(5, 'national_id', 'pending'))), 'ok', 'which is rejected');
select is(pg_temp.document(5, 'national_id') ->> 'state', 'rejected', 'the driver sees the rejection');
select is(pg_temp.blockers(5), '[]'::jsonb, 'but the earlier one is still valid');
-- Waiting too long for a review.
select is(pg_temp.save(5, 'national_id', private.today()), 'ok', 'sends one that ends today');
update app.driver_documents set expires_on = private.today() - 1 where id = pg_temp.document_id(5, 'national_id', 'pending');
select is(pg_temp.review_all(5), 'document_expired', 'an expired document cannot be approved');
select is(pg_temp.document(5, 'national_id') ->> 'state', 'expired', 'so the driver is asked for another');

-- Changing the vehicle ----------------------------------------------------------
select is(pg_temp.run(5, 'api.save_vehicle(''economy'', ''Toyota Corolla'', 2019, ''White'', ''سنق 4826'')')
  ::jsonb -> 'online_blockers', '[]'::jsonb, 'saving the same vehicle changes nothing');
select is(pg_temp.run(5, 'api.save_vehicle(''economy'', ''Toyota Corolla'', 2019, ''Red'', ''سنق 4826'')')
  ::jsonb -> 'online_blockers', '["vehicle_not_approved"]'::jsonb,
  'T-DOC-2: a vehicle change waiting for review blocks going online');
select is(pg_temp.document(5, 'vehicle_licence') ->> 'state', 'approved', 'the same plate keeps its licence');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''rejected'', ''Wrong colour'')', pg_temp.vehicle_id(5))),
  'ok', 'rejects the change');
select is(pg_temp.setup(5) #>> '{vehicle,reject_reason}', 'Wrong colour', 'the driver sees why');
select is(pg_temp.run(5, 'api.save_vehicle(''economy'', ''Kia Rio'', 2020, ''Red'', ''سنق 1111'')')
  ::jsonb -> 'online_blockers', '["vehicle_not_approved", "document_missing"]'::jsonb,
  'a new plate needs a new licence');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''approved'', null)', pg_temp.vehicle_id(5))), 'ok', 'approves it');
select is(pg_temp.save(5, 'vehicle_licence', private.today() + 700), 'ok', 'sends the new licence');
update app.driver_documents set status = 'replaced' where id = pg_temp.document_id(5, 'national_id', 'pending');
select is(pg_temp.review_all(5), 'ok', 'which is approved');
select is(pg_temp.blockers(5), '[]'::jsonb, 'and nothing blocks the driver');

-- A second driver: one plate, rejection, and changing the decision ----------------
select ok(pg_temp.run(6, 'api.save_driver_details(''Samir Adel Fathy'', ''1990-01-01'', ''dokki'')')::jsonb is not null, 'details');
select ok(pg_temp.run(6, 'api.save_vehicle(''comfort'', ''Kia Rio'', 2022, ''Red'', ''سنق 1111'')')::jsonb is not null,
  'the driver is not told that the plate is taken');
select is(pg_temp.save_all(6), 'ok', 'documents');
select is(pg_temp.run(6, 'api.submit_onboarding()')::jsonb ->> 'status', 'submitted', 'sent');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''approved'', null)', pg_temp.vehicle_id(6))), 'plate_in_use',
  'one plate belongs to one driver');
select is(pg_temp.run(2, format('api.admin_get_driver(%L)', pg_temp.id(6)))::jsonb ->> 'plate_holder', pg_temp.id(5)::text,
  'staff can find who has the plate');
select is(pg_temp.run(2, format('api.admin_get_driver(%L)', pg_temp.id(5)))::jsonb ->> 'plate_holder', null,
  'a driver does not clash with their own plate');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''rejected'', null)', pg_temp.id(6))), 'reason_required',
  'a rejection needs a reason');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''rejected'', ''Details don''''t match'')', pg_temp.id(6))), 'ok',
  'rejects the application');
select is(pg_temp.setup(6) ->> 'review_note', 'Details don''t match', 'the driver sees why');
select is(pg_temp.run(6, statement), 'invalid_state', format('T-DOC-2: a rejected driver cannot call %s', statement))
from unnest(array['api.submit_onboarding()', 'api.start_document_upload(''photo'')',
  'api.save_document(''photo'', ''x'', null, null)',
  'api.save_vehicle(''comfort'', ''Kia Rio'', 2022, ''Red'', ''سنق 2222'')',
  'api.save_driver_details(''Samir Adel Fathy'', ''1990-01-01'', ''dokki'')']) statement;
select is(pg_temp.run(2, 'api.admin_list_drivers(''rejected'', 1, null)')::jsonb -> 'total', '1'::jsonb, 'listed as rejected');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''returned'', '''')', pg_temp.id(6))), 'reason_required',
  'changing the decision needs a reason');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''returned'', ''Fix the plate'')', pg_temp.id(6))), 'ok',
  'ADM-1: staff change the decision');
select ok(pg_temp.run(2, 'api.admin_list_drivers(''waiting'', 1, null)')::jsonb -> 'drivers' @> jsonb_build_array(
    jsonb_build_object('user_id', pg_temp.id(6), 'status', 'draft')),
  'staff still find a driver they sent back, among those they wait for');
select is(pg_temp.setup(6) ->> 'status', 'draft', 'the driver can continue');
select ok(pg_temp.run(6, 'api.save_vehicle(''comfort'', ''Kia Rio'', 2022, ''Red'', ''سنق 2222'')')::jsonb is not null, 'fixes the plate');
select is(pg_temp.run(6, 'api.submit_onboarding()'), 'setup_incomplete', 'the new plate needs a licence first');
select is(pg_temp.save(6, 'vehicle_licence', private.today() + 700), 'ok', 'sends it');
select is(pg_temp.run(6, 'api.submit_onboarding()')::jsonb ->> 'review_note', null, 'sending clears the note');
select is(pg_temp.review_all(6), 'ok', 'documents approved');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''approved'', null)', pg_temp.vehicle_id(6))), 'ok', 'vehicle approved');
-- Documents were checked against the name and birth date.
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''returned'', ''Fix the area'')', pg_temp.id(6))), 'ok', 'returned');
select ok(pg_temp.run(6, 'api.save_driver_details(''Samir Adel Fathy'', ''1990-01-01'', ''giza'')')::jsonb is not null, 'another area');
select is((select count(*) from app.driver_documents where driver_id = pg_temp.id(6) and status = 'approved'), 5::bigint,
  'keeps the approvals');
select is(pg_temp.save(6, 'photo', null), 'ok', 'a new photo waits beside the approved one');
select ok(pg_temp.run(6, 'api.save_driver_details(''Someone Else Entirely'', ''1990-01-01'', ''giza'')')::jsonb is not null, 'another name');
select is((select string_agg(distinct status || ' ' || (reviewed_by is null), ',') from app.driver_documents
  where driver_id = pg_temp.id(6) and status <> 'replaced'), 'pending true', 'needs every document checked again');
select is(pg_temp.run(6, 'api.submit_onboarding()')::jsonb ->> 'status', 'submitted', 'sent again');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''approved'', null)', pg_temp.id(6))), 'review_incomplete',
  'another person cannot use the old approvals');
select is(pg_temp.review_all(6), 'ok', 'approved again');
select ok(pg_temp.run(2, format('api.admin_review_driver(%L, ''returned'', ''Fix the date'')', pg_temp.id(6))) = 'ok'
  and pg_temp.run(6, 'api.save_driver_details(''Someone Else Entirely'', ''1990-01-02'', ''giza'')')::jsonb is not null, 'another birth date');
select is((select count(*) from app.driver_documents where driver_id = pg_temp.id(6) and status = 'pending'), 5::bigint,
  'does the same');
select ok(pg_temp.run(6, 'api.submit_onboarding()') like '{%' and pg_temp.review_all(6) = 'ok', 'sent and approved');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''rejected'', ''Mistake'')', pg_temp.id(6))), 'ok', 'rejected again');
select is(pg_temp.run(2, format('api.admin_review_driver(%L, ''approved'', null)', pg_temp.id(6))), 'reason_required',
  'approving after a rejection needs a reason');
select is(pg_temp.run(1, format('api.admin_review_driver(%L, ''approved'', ''Checked again'')', pg_temp.id(6))), 'ok',
  'a rejection can become an approval');
select is(pg_temp.setup(6) ->> 'status', 'approved', 'and the driver is approved');

-- Withdrawing an approval -------------------------------------------------------
create temp table photo as select pg_temp.document_id(6, 'photo', 'approved') as id;
select is(pg_temp.run(n, format('api.admin_review_document(%L, ''withdrawn'', %L)', p.id, c.reason)), expected, why)
from photo p, (values (3, 'Fake', 'not_allowed', 'support cannot withdraw an approval'),
  (2, ' ', 'reason_required', 'withdrawing needs a reason'),
  (2, 'Another person', 'ok', 'staff withdraw an approval'),
  (2, 'Another person', 'already_reviewed', 'only once')) c (n, reason, expected, why);
select is(pg_temp.document(6, 'photo') ->> 'reject_reason', 'Another person', 'the driver sees why');
select is(pg_temp.blockers(6), '["document_missing"]'::jsonb, 'and cannot go online');
select is((select photo_path from app.profiles where id = pg_temp.id(6)), null, 'the profile photo is gone');
select is((select row(before ->> 'status', after ->> 'status', reason)::text from app.audit_log a, photo p
  where action = 'document.review' and target_id = p.id::text and after ->> 'status' <> 'approved'),
  '(approved,withdrawn,"Another person")', 'and the audit log has it');
-- Changing a rejection.
select is(pg_temp.run(n, format('api.admin_review_document(%L, ''restored'', %L)', p.id, c.reason)), expected, why)
from photo p, (values (3, 'Fine', 'not_allowed', 'support cannot change a rejection'),
  (2, ' ', 'reason_required', 'changing a rejection needs a reason'),
  (2, 'Same person after all', 'ok', 'staff approve a rejected document after all'),
  (2, 'Same person after all', 'already_reviewed', 'only once')) c (n, reason, expected, why);
select is(pg_temp.document(6, 'photo') - 'changed_on', '{"kind": "photo", "state": "approved", "reject_reason": null,
  "expires_on": null, "days_left": null}'::jsonb, 'the driver no longer sees a reason');
select is(pg_temp.blockers(6), '[]'::jsonb, 'and can go online again');
select isnt((select photo_path from app.profiles where id = pg_temp.id(6)), null, 'the profile photo is back');
select is((select row(before ->> 'status', after ->> 'status', reason)::text from app.audit_log a, photo p
  where target_id = p.id::text and after ->> 'status' = 'restored'),
  '(rejected,restored,"Same person after all")', 'the audit log has the reason');
select ok(pg_temp.save(6, 'photo', null) = 'ok' and pg_temp.run(2, format('api.admin_review_document(%L, ''rejected'', ''Dark'')',
  pg_temp.document_id(6, 'photo', 'pending'))) = 'ok', 'a newer photo is rejected');
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''restored'', ''Readable'')',
  pg_temp.document_id(6, 'photo', 'rejected'))), 'ok', 'and approved after all');
select is((select status from app.driver_documents d, photo p where d.id = p.id), 'replaced', 'so it replaces the earlier one');
create temp table record as select pg_temp.document_id(6, 'criminal_record', 'approved') as id;
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''withdrawn'', ''x'')', id)), 'ok', 'withdraws the record') from record;
update app.driver_documents set expires_on = private.today() - 1 where id = (select id from record);
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''restored'', ''x'')', id)), 'document_expired',
  'an expired document stays rejected') from record;
update app.driver_documents set expires_on = private.today() + 9 where id = (select id from record);
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''restored'', ''x'')', id)), 'ok', 'a valid one does not') from record;
select ok(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''withdrawn'', ''x'')', pg_temp.vehicle_id(6))) = 'ok'
  and pg_temp.run(2, format('api.admin_review_vehicle(%L, ''restored'', ''x'')', pg_temp.vehicle_id(6))) = 'ok',
  'a vehicle can be approved after all too');
select is(pg_temp.blockers(6), '[]'::jsonb, 'and nothing blocks the driver');
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''withdrawn'', ''x'')', pg_temp.document_id(6, 'photo', 'approved'))),
  'ok', 'withdraws the photo again');

select is(pg_temp.save(6, 'photo', null), 'ok', 'the driver sends another');
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''withdrawn'', ''x'')', pg_temp.document_id(6, 'photo', 'pending'))),
  'already_reviewed', 'a document that waits is rejected, not withdrawn');
select is(pg_temp.review_all(6), 'ok', 'which is approved');
select is(pg_temp.save(6, 'photo', null), 'ok', 'and a newer one waits');
select is(pg_temp.run(2, format('api.admin_review_document(%L, ''withdrawn'', ''x'')', pg_temp.document_id(6, 'photo', 'approved'))),
  'ok', 'the approved one can go while the newer one waits');
select is(pg_temp.document(6, 'photo') ->> 'state', 'pending', 'which leaves the newer one');

-- Suspended -------------------------------------------------------------------
update app.drivers set status = 'suspended', suspended_from = 'approved' where user_id = pg_temp.id(6);
select is(pg_temp.run(6, statement), 'account_suspended', format('a suspended driver cannot call %s', statement))
from unnest(array['api.start_document_upload(''photo'')', 'api.submit_onboarding()',
  'api.save_vehicle(''comfort'', ''Kia Rio'', 2022, ''Red'', ''سنق 3333'')']) statement;

select is(pg_temp.run(2, format('api.admin_review_document(%L, ''approved'', null)', pg_temp.document_id(6, 'photo', 'pending'))),
  'invalid_state', 'staff approve nothing for a suspended driver');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''withdrawn'', ''Sold the car'')', pg_temp.vehicle_id(6))), 'ok',
  'but can withdraw the vehicle, which frees its plate');
select ok(pg_temp.run(5, 'api.save_vehicle(''comfort'', ''Kia Rio'', 2022, ''Red'', ''سنق 2222'')') like '{%'
  and pg_temp.run(2, format('api.admin_review_vehicle(%L, ''approved'', null)', pg_temp.vehicle_id(5))) = 'ok',
  'so the new owner can use it');
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''restored'', ''x'')', pg_temp.vehicle_id(6))), 'invalid_state',
  'nothing is approved again for a suspended driver');
update app.drivers set status = 'approved', suspended_from = null where user_id = pg_temp.id(6);
select is(pg_temp.run(2, format('api.admin_review_vehicle(%L, ''restored'', ''x'')', pg_temp.vehicle_id(6))), 'plate_in_use',
  'and a plate that somebody else has now is refused');

-- Limits ----------------------------------------------------------------------
delete from app.rate_limits;
select is((select string_agg(distinct left(pg_temp.run(5, 'api.start_document_upload(''photo'')'), 1), '')
  from generate_series(1, 40)), '{', '40 upload links an hour are fine');
select is(pg_temp.run(5, 'api.start_document_upload(''photo'')'), 'rate_limited', 'the 41st is refused');
update app.rate_limits set window_start = window_start - interval '1 hour';
select is(left(pg_temp.run(5, 'api.start_document_upload(''photo'')'), 1), '{', 'an hour later it works again');

-- Files: nothing in Storage is open to clients ------------------------------------
select is((select array_agg(id || ' ' || public || ' ' || file_size_limit || ' ' || allowed_mime_types::text order by id)
  from storage.buckets), array['driver-documents false 10485760 {image/jpeg}', 'profile-photos false 10485760 {image/jpeg}'],
  'both buckets are private, limited to 10 MB, and take JPEG only');
select is((select count(*) from pg_policies where schemaname = 'storage'), 0::bigint, 'no storage policy lets clients in');
select is(pg_temp.run(5, '(select count(*) from storage.objects)'), '0', 'T-DOC-1: drivers cannot list files');
select is(pg_temp.run(2, '(select count(*) from storage.objects)'), '0', 'staff cannot list files either');

select * from finish();
rollback;
