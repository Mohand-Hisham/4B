-- ADM-7 and T-AUTH-3: staff roles need MFA, and suspended or revoked people lose access.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

-- 1 super admin, 2 operations, 3 support, 4 finance, 5 second super admin, 6 not staff yet,
-- 7 rider and driver, 8 rider.
insert into auth.users (id, phone, email)
select ('00000000-0000-4000-8000-00000000000' || n)::uuid,
       case when n > 6 then '20100000000' || n end,
       case when n <= 6 then n || '@example.test' end
from generate_series(1, 8) n;
insert into auth.sessions (id, user_id)
select ('00000000-0000-4000-9000-00000000000' || n)::uuid,
       ('00000000-0000-4000-8000-00000000000' || n)::uuid
from generate_series(1, 8) n;
insert into app.staff (user_id, role) values
  ('00000000-0000-4000-8000-000000000001', 'super_admin'),
  ('00000000-0000-4000-8000-000000000002', 'operations'),
  ('00000000-0000-4000-8000-000000000003', 'support'),
  ('00000000-0000-4000-8000-000000000004', 'finance'),
  ('00000000-0000-4000-8000-000000000005', 'super_admin');
insert into app.profiles (id, display_name, locale) values
  ('00000000-0000-4000-8000-000000000007', 'Both', 'en'),
  ('00000000-0000-4000-8000-000000000008', 'Rider', 'en');
insert into app.riders (user_id) values
  ('00000000-0000-4000-8000-000000000007'), ('00000000-0000-4000-8000-000000000008');
insert into app.drivers (user_id, status) values ('00000000-0000-4000-8000-000000000007', 'approved');

create function pg_temp.act_as(n int, aal text default 'aal2') returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object(
    'sub', '00000000-0000-4000-8000-00000000000' || n, 'role', 'authenticated', 'aal', aal,
    'session_id', '00000000-0000-4000-9000-00000000000' || n)::text, true)
$$;
create function pg_temp.sessions(n int) returns bigint language sql as $$
  select count(*) from auth.sessions
  where user_id = ('00000000-0000-4000-8000-00000000000' || n)::uuid
$$;
-- Runs one statement as that person and returns 'ok' or the error.
create function pg_temp.attempt(n int, aal text, statement text) returns text language plpgsql as $$
declare
  result text := 'ok';
begin
  perform pg_temp.act_as(n, aal);
  perform set_config('role', 'authenticated', true);
  begin
    execute statement;
    raise exception 'undo';
  exception when others then
    if sqlerrm <> 'undo' then result := sqlerrm; end if;
  end;
  perform set_config('role', 'postgres', true);
  return result;
end
$$;

-- Who may do what. attempt() rolls each success back.
select is(pg_temp.attempt(n, aal, statement), expected, format('%s at %s, person %s: %s', what, aal, n, expected))
from (values
  ('who am I', 'select api.admin_get_me()'),
  ('save staff', $$select api.admin_save_staff('00000000-0000-4000-8000-000000000006', 'support', true, 'New')$$),
  ('suspend rider', $$select api.admin_set_rider_status('00000000-0000-4000-8000-000000000008', 'suspended', 'Abuse')$$),
  ('suspend driver', $$select api.admin_set_driver_status('00000000-0000-4000-8000-000000000007', 'suspended', 'Abuse')$$)
) s (what, statement),
lateral (values
  (1, 'aal2', 'ok'),
  (2, 'aal2', case what when 'save staff' then 'not_allowed' else 'ok' end),
  (3, 'aal2', case what when 'save staff' then 'not_allowed' else 'ok' end),
  (4, 'aal2', case what when 'who am I' then 'ok' else 'not_allowed' end),
  (1, 'aal1', 'mfa_required'), (2, 'aal1', 'mfa_required'),
  (3, 'aal1', 'mfa_required'), (4, 'aal1', 'mfa_required'),
  (6, 'aal2', 'not_allowed'), (7, 'aal2', 'not_allowed')
) p (n, aal, expected);

-- Input checks on staff changes.
select is(pg_temp.attempt(1, 'aal2', format('select api.admin_save_staff(%L, %L, true, %L)', target, role, reason)),
  expected, format('save staff rejects %s', why))
from (values
  ('00000000-0000-4000-8000-000000000001', 'support', 'x', 'cannot_change_self', 'changing yourself'),
  ('00000000-0000-4000-8000-000000000006', 'boss', 'x', 'invalid_input', 'an unknown role'),
  ('00000000-0000-4000-8000-000000000006', 'support', ' ', 'reason_required', 'a blank reason'),
  ('00000000-0000-4000-8000-000000000006', 'support', null, 'reason_required', 'a missing reason'),
  ('00000000-0000-4000-8000-000000000007', 'support', 'x', 'invalid_target', 'a phone account'),
  ('00000000-0000-4000-8000-0000000000ff', 'support', 'x', 'invalid_target', 'an unknown account')
) c (target, role, reason, expected, why);

-- Granting and revoking a role, with an audit entry each time.
select pg_temp.act_as(1);
set local role authenticated;
select lives_ok($$select api.admin_save_staff('00000000-0000-4000-8000-000000000006', 'support', true, 'New hire')$$, 'adds staff');
select is(api.admin_get_me(), '{"role": "super_admin", "email": "1@example.test"}'::jsonb, 'reads my own role');
reset role;
select pg_temp.act_as(6);
set local role authenticated;
select is(api.admin_get_me() ->> 'role', 'support', 'the new role works at once');
reset role;
select pg_temp.act_as(1);
set local role authenticated;
select lives_ok($$select api.admin_save_staff('00000000-0000-4000-8000-000000000006', 'support', false, 'Left')$$, 'revokes staff');
reset role;
select is(pg_temp.sessions(6), 0::bigint, 'revoking ends every session');
select is(pg_temp.attempt(6, 'aal2', 'select api.admin_get_me()'), 'not_authenticated',
  'a revoked staff token stops working at once');
select is((select array_agg(row(action, target_id, role, reason, before ->> 'active', after ->> 'active')::text order by id)
  from app.audit_log),
  array[
    '(staff.save,00000000-0000-4000-8000-000000000006,super_admin,"New hire",,true)',
    '(staff.save,00000000-0000-4000-8000-000000000006,super_admin,Left,true,false)'],
  'both changes are in the audit log');

-- Even with a session, revoked staff are refused.
insert into auth.sessions (id, user_id) values
  ('00000000-0000-4000-9000-000000000006', '00000000-0000-4000-8000-000000000006');
select is(pg_temp.attempt(6, 'aal2', 'select api.admin_get_me()'), 'not_allowed', 'revoked staff have no role');

-- Suspending a rider.
select pg_temp.act_as(3);
set local role authenticated;
select lives_ok($$select api.admin_set_rider_status('00000000-0000-4000-8000-000000000008', 'suspended', 'Abuse')$$, 'suspends a rider');
reset role;
select is(pg_temp.sessions(8), 0::bigint, 'suspending ends every session');
select is(pg_temp.attempt(8, 'aal1', 'select api.get_account()'), 'not_authenticated',
  'a suspended rider''s token stops working at once');
insert into auth.sessions (id, user_id) values
  ('00000000-0000-4000-9000-000000000008', '00000000-0000-4000-8000-000000000008');
select pg_temp.act_as(8);
set local role authenticated;
select is(api.get_account() ->> 'rider_status', 'suspended', 'after signing in again the app can explain why');
select throws_ok(format($$select api.save_account(%L, 'New name', 'en', 'draft-1', 'draft-1')$$, a),
  'P0001', 'account_suspended', format('a suspended rider cannot save as %s', a))
from unnest(array['rider', 'driver']) a;
reset role;
select pg_temp.act_as(3);
set local role authenticated;
select lives_ok($$select api.admin_set_rider_status('00000000-0000-4000-8000-000000000008', 'active', 'Appeal')$$, 'restores a rider');
reset role;
select is((select status from app.riders where user_id = '00000000-0000-4000-8000-000000000008'), 'active', 'restored');

-- A suspended driver goes back to the status they had.
select pg_temp.act_as(2);
set local role authenticated;
select lives_ok($$select api.admin_set_driver_status('00000000-0000-4000-8000-000000000007', 'suspended', 'Complaint')$$, 'suspends a driver');
select lives_ok($$select api.admin_set_driver_status('00000000-0000-4000-8000-000000000007', 'suspended', 'Again')$$, 'suspending twice is safe');
select lives_ok($$select api.admin_set_driver_status('00000000-0000-4000-8000-000000000007', 'restored', 'Cleared')$$, 'restores a driver');
select throws_ok($$select api.admin_set_driver_status('00000000-0000-4000-8000-000000000007', 'approved', 'x')$$,
  'P0001', 'invalid_input', 'cannot approve a driver this way');
select throws_ok($$select api.admin_set_driver_status('00000000-0000-4000-8000-000000000008', 'suspended', 'x')$$,
  'P0001', 'invalid_target', 'cannot suspend someone who is not a driver');
reset role;
select is((select status from app.drivers), 'approved', 'the earlier status is back');
select is((select status from app.riders where user_id = '00000000-0000-4000-8000-000000000007'), 'active',
  'their rider profile was not touched');

-- A phone account needs a code that was redeemed just now.
create function pg_temp.otp_refused() returns boolean language sql as $$
  select private.access_token_hook('{"user_id": "00000000-0000-4000-8000-000000000008",
    "authentication_method": "otp", "claims": {}}') ? 'error'
$$;
select ok(pg_temp.otp_refused(), 'no code was issued: refused');
select api.issue_login_code('201000000008', '123456', '654321');
select ok(pg_temp.otp_refused(), 'the code was not redeemed: refused');
select api.redeem_login_code('201000000008', '000000');
select ok(pg_temp.otp_refused(), 'a wrong code was tried: refused');
select api.redeem_login_code('201000000008', '654321');
select ok(not pg_temp.otp_refused(), 'the code was redeemed: allowed');
update app.login_codes set redeemed_at = now() - interval '2 minutes';
select ok(pg_temp.otp_refused(), 'redeemed too long ago: refused');
update app.login_codes set redeemed_at = now();

-- Tokens: passwords and authenticator codes are for staff, phone codes for everyone else.
select is(private.access_token_hook(jsonb_build_object(
    'user_id', '00000000-0000-4000-8000-00000000000' || n, 'authentication_method', method,
    'claims', '{"aal": "aal1"}'::jsonb)) ? 'error',
  refused, format('person %s with %s: refused is %s', n, method, refused))
from (values
  (1, 'password', false), (1, 'totp', false), (1, 'token_refresh', false),
  (1, 'otp', true), (1, 'magiclink', true), (1, 'recovery', true), (1, 'invite', true),
  (6, 'password', true), (6, 'totp', true), (6, 'token_refresh', true),
  (8, 'otp', false), (8, 'token_refresh', false), (8, 'password', true), (8, 'totp', true),
  (8, 'anonymous', true), (9, 'otp', true), (9, 'token_refresh', true)
) c (n, method, refused);
select is(private.access_token_hook('{"user_id": "00000000-0000-4000-8000-000000000008",
  "authentication_method": "otp", "claims": {"aal": "aal1", "x": 1}}'),
  '{"claims": {"aal": "aal1", "x": 1}}'::jsonb, 'claims pass through unchanged');

select * from finish();
rollback;
