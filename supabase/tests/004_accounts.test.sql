-- ACC-2 and ACC-5: rider and driver profiles on one phone, and recorded consent.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

insert into auth.users (id, phone, email) values
  ('00000000-0000-4000-8000-000000000001', '201000000001', null),
  ('00000000-0000-4000-8000-000000000002', '201000000002', null),
  ('00000000-0000-4000-8000-000000000009', null, 'staff@example.test');
insert into auth.sessions (id, user_id) values
  ('00000000-0000-4000-9000-000000000001', '00000000-0000-4000-8000-000000000001'),
  ('00000000-0000-4000-9000-000000000002', '00000000-0000-4000-8000-000000000002'),
  ('00000000-0000-4000-9000-000000000009', '00000000-0000-4000-8000-000000000009');
update app.app_settings set value = '"t1"' where key = 'terms_version';
update app.app_settings set value = '"p1"' where key = 'privacy_version';

create function pg_temp.act_as(n int) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-4000-8000-00000000000' || n, 'role', 'authenticated', 'aal', 'aal1',
    'session_id', '00000000-0000-4000-9000-00000000000' || n)::text, true)
$$;

set local role anon;
select throws_ok('select api.get_account()', '42501', null, 'anon has no account');
select throws_ok($$select api.save_account('rider', 'Mona', 'ar', 't1', 'p1')$$,
  '42501', null, 'anon cannot register');
reset role;

-- A signed-in token without a live session.
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
set local role authenticated;
select throws_ok('select api.get_account()', 'P0001', 'not_authenticated', 'no session, no account');
select throws_ok($$select api.save_account('rider', 'Mona', 'ar', 't1', 'p1')$$,
  'P0001', 'not_authenticated', 'no session, no registration');
reset role;

select pg_temp.act_as(1);
set local role authenticated;
select is(api.get_account(), '{"display_name": null, "locale": null, "rider_status": null,
  "driver_status": null, "consent_required": true, "terms_version": "t1",
  "privacy_version": "p1"}'::jsonb, 'a new phone has no profile and must consent');

select throws_ok(format('select api.save_account(%L, %L, %L, %L, %L)', a, n, l, t, p),
  'P0001', e, format('rejects %s', why))
from (values
  ('admin', 'Mona', 'ar', 't1', 'p1', 'invalid_input', 'an unknown app'),
  (null, 'Mona', 'ar', 't1', 'p1', 'invalid_input', 'a missing app'),
  ('rider', 'Mona', 'fr', 't1', 'p1', 'invalid_input', 'an unknown language'),
  ('rider', 'Mona', null, 't1', 'p1', 'invalid_input', 'a missing language'),
  ('rider', null, 'ar', 't1', 'p1', 'invalid_name', 'a missing name'),
  ('rider', ' M ', 'ar', 't1', 'p1', 'invalid_name', 'a one-letter name'),
  ('rider', repeat('m', 61), 'ar', 't1', 'p1', 'invalid_name', 'a 61-letter name'),
  ('rider', E'Mona\u202Eevil', 'ar', 't1', 'p1', 'invalid_name', 'a text-direction override'),
  ('rider', E'Mo\u0007na', 'ar', 't1', 'p1', 'invalid_name', 'a control character'),
  ('rider', E'\u200B\u200B', 'ar', 't1', 'p1', 'invalid_name', 'an invisible name'),
  ('rider', E'Mo\u061Cna', 'ar', 't1', 'p1', 'invalid_name', 'an Arabic direction mark'),
  ('rider', E'Mo\uFEFFna', 'ar', 't1', 'p1', 'invalid_name', 'an invisible space'),
  ('rider', '123', 'ar', 't1', 'p1', 'invalid_name', 'a name without letters'),
  ('rider', 'Mona', 'ar', 't0', 'p1', 'document_version_outdated', 'old terms'),
  ('rider', 'Mona', 'ar', 't1', null, 'document_version_outdated', 'missing privacy consent')
) c (a, n, l, t, p, e, why);

select is(api.save_account('rider', '  منى   علي ', 'ar', 't1', 'p1') ->> 'display_name',
  'منى علي', 'registers a rider and tidies the name');
select is(api.get_account() - 'terms_version' - 'privacy_version',
  '{"display_name": "منى علي", "locale": "ar", "rider_status": "active", "driver_status": null,
    "consent_required": false}'::jsonb, 'the rider is active and has consented');

select lives_ok($$select api.save_account('rider', 'Mona', 'en', 't1', 'p1')$$, 'saving again is safe');
select is(api.save_account('driver', 'Mona', 'en', 't1', 'p1') ->> 'driver_status', 'draft',
  'the same phone can also be a driver');
select is(api.get_account() ->> 'rider_status', 'active', 'and stays a rider');
reset role;

select is((select count(*) from app.consents), 2::bigint, 'each document is recorded once per version');
select is((select count(*) from app.profiles), 1::bigint, 'both apps share one profile');

-- A new version asks again, and keeps the old record.
update app.app_settings set value = '"t2"' where key = 'terms_version';
set local role authenticated;
select is((api.get_account() ->> 'consent_required')::boolean, true, 'new terms need new consent');
select lives_ok($$select api.save_account('rider', 'Mona', 'en', 't2', 'p1')$$, 'accepts the new terms');
select is((api.get_account() ->> 'consent_required')::boolean, false, 'consent is up to date');
reset role;
select is((select array_agg(version order by version) from app.consents where document = 'terms'),
  array['t1', 't2'], 'the earlier consent is kept');

-- Append-only, even for the table owner.
select throws_ok('update app.consents set version = ''x''', 'P0001', 'append_only', 'consents: no update');
select throws_ok('delete from app.consents', 'P0001', 'append_only', 'consents: no delete');
select throws_ok('truncate app.consents', 'P0001', 'append_only', 'consents: no truncate');
insert into app.audit_log (staff_id, role, action, target_type, target_id)
values ('00000000-0000-4000-8000-000000000009', 'support', 'test', 'test', 'x');
select throws_ok('update app.audit_log set action = ''x''', 'P0001', 'append_only', 'audit log: no update');
select throws_ok('delete from app.audit_log', 'P0001', 'append_only', 'audit log: no delete');
select throws_ok('truncate app.audit_log', 'P0001', 'append_only', 'audit log: no truncate');

-- One person never sees another.
select pg_temp.act_as(2);
set local role authenticated;
select is(api.get_account() ->> 'display_name', null, 'another phone sees nothing of the first');
reset role;

-- A staff login is not a passenger account.
select pg_temp.act_as(9);
set local role authenticated;
select throws_ok($$select api.save_account('rider', 'Staff', 'en', 't2', 'p1')$$,
  'P0001', 'phone_required', 'an email account cannot register');
reset role;

-- Only our numbers, and nobody signs up by email.
select is(private.before_user_created_hook(jsonb_build_object('user', jsonb_build_object('phone', p, 'email', m)))
  ? 'error', refused, format('sign-up with "%s" and "%s": refused is %s', p, m, refused))
from (values
  ('201012345678', '', false), ('201112345678', '', false), ('201212345678', '', false),
  ('201512345678', '', false), ('201312345678', '', true), ('20101234567', '', true),
  ('2010123456789', '', true), ('16505550100', '', true), ('20223456789', '', true),
  ('', 'a@example.test', true), ('201012345678', 'a@example.test', true), ('', '', true),
  (null, null, true)
) c (p, m, refused);

select * from finish();
rollback;
