-- T-AUTH-1 in the database: expiry, attempts, resend and limits.
begin;
create extension if not exists pgtap with schema extensions;

select no_plan();

create function pg_temp.redeem(phone text, code text) returns text language sql as $$
  select coalesce(r ->> 'token', r ->> 'error') from api.redeem_login_code(phone, code) r
$$;

-- Issuing.
select throws_ok(format('select api.issue_login_code(%L, %L, %L)', p, t, c), 'P0001', e, why)
from (values
  ('16505550100', '1234567890', null, 'phone_not_supported', 'a foreign number is refused'),
  (null, '1234567890', null, 'phone_not_supported', 'a missing number is refused'),
  ('201000000001', '12345', null, 'invalid_input', 'a short server token is refused'),
  ('201000000001', null, null, 'invalid_input', 'a missing server token is refused'),
  ('201000000001', '1234567890', '12345', 'invalid_input', 'a short test code is refused')
) c (p, t, c, e, why);

select matches(api.issue_login_code('201000000001', '1234567890', null), '^[0-9]{6}$', 'a code has six digits');
select isnt(api.issue_login_code('201000000002', '1234567890', null),
            api.issue_login_code('201000000003', '1234567890', null), 'codes are random');
select ok(not exists (select from app.login_codes c where c::text ~ '1234567890|20100000000'),
  'neither the token nor the phone number is stored in readable form');

-- Attempts. Guesses count even though each call reports a failure.
select is(api.issue_login_code('201000000010', '1111111111', '123456'), '123456', 'test numbers get a fixed code');
select is(pg_temp.redeem('201000000010', '000000'), 'code_invalid', format('wrong guess %s', n))
from generate_series(1, 4) n;
select is(pg_temp.redeem('201000000010', '123456'), '1111111111', 'the fifth attempt can still be right');
select is(pg_temp.redeem('201000000010', '123456'), 'code_expired', 'a sixth attempt is refused, even if right');

select api.issue_login_code('201000000011', '2222222222', '123456');
select is(pg_temp.redeem('201000000011', '123456'), '2222222222', 'a right code works');
select is(pg_temp.redeem('+20 100 000 0011', '123456'), 'code_expired', 'only the exact number format matches');
select is(pg_temp.redeem('201000000011', '123456'), '2222222222', 'a lost reply can be retried');
select is(pg_temp.redeem('201000000012', '123456'), 'code_expired', 'another number''s code does not work');
select is(pg_temp.redeem('201000000011', null), 'code_invalid', 'a missing code is wrong');

-- Expiry.
select api.issue_login_code('201000000013', '3333333333', '123456');
update app.login_codes set expires_at = now()
where phone_hash = private.phone_hash('201000000013');
select is(pg_temp.redeem('201000000013', '123456'), 'code_expired', 'an expired code is refused');
select api.issue_login_code('201000000014', '3333333333', '123456');
select is((select expires_at - created_at from app.login_codes
  where phone_hash = private.phone_hash('201000000014')), interval '5 minutes', 'codes last five minutes');

-- Resend: only the newest code works.
select api.issue_login_code('201000000015', '4444444444', '111111');
select api.issue_login_code('201000000015', '5555555555', '222222');
select is(pg_temp.redeem('201000000015', '111111'), 'code_invalid', 'a resend replaces the old code');
select is(pg_temp.redeem('201000000015', '222222'), '5555555555', 'the new code works');

-- Five an hour for each phone.
select lives_ok($$select api.issue_login_code('201000000016', '6666666666', null)$$, format('request %s of 5', n))
from generate_series(1, 5) n;
select throws_ok($$select api.issue_login_code('201000000016', '6666666666', null)$$,
  'P0001', 'rate_limited', 'the sixth request in an hour is refused');
select lives_ok($$select api.issue_login_code('201000000017', '6666666666', null)$$, 'other phones are unaffected');
update app.login_codes set created_at = now() - interval '61 minutes'
where phone_hash = private.phone_hash('201000000016');
select lives_ok($$select api.issue_login_code('201000000016', '6666666666', null)$$, 'an hour later it works again');
select is((select count(*) from app.login_codes where phone_hash = private.phone_hash('201000000016')),
  1::bigint, 'old codes are deleted');

-- An undelivered code doesn't replace a delivered one or use up the hourly limit.
select api.issue_login_code('201000000018', '7777777777', '111111');
select api.issue_login_code('201000000018', '8888888888', '222222');
select api.discard_login_code('201000000018', '222222');
select is(pg_temp.redeem('201000000018', '222222'), 'code_invalid', 'a discarded code does not work');
select is(pg_temp.redeem('201000000018', '111111'), '7777777777', 'the delivered code before it still works');
select lives_ok($$select api.discard_login_code('201000000019', api.issue_login_code('201000000019', '6666666666', null))$$,
  format('failed delivery %s of 20', n)) from generate_series(1, 20) n;
select throws_ok($$select api.issue_login_code('201000000019', '6666666666', null)$$,
  'P0001', 'rate_limited', 'failed deliveries have their own, higher limit');

-- Which sign-ins get an access token.
insert into auth.users (id, phone) values ('00000000-0000-4000-8000-0000000000f1', '201000000020');
create function pg_temp.may_sign_in() returns boolean language sql as $$
  select private.access_token_hook('{"user_id":"00000000-0000-4000-8000-0000000000f1","authentication_method":"otp","claims":{}}') ? 'claims'
$$;
select api.issue_login_code('201000000020', '9999999999', '123456');
select ok(not pg_temp.may_sign_in(), 'no token before the code is redeemed');
select pg_temp.redeem('201000000020', '123456');
select ok(pg_temp.may_sign_in(), 'a token after the code is redeemed');
select api.issue_login_code('201000000020', '9999999998', '123456');
select ok(not pg_temp.may_sign_in(), 'an earlier redemption does not cover a newer code');

-- An email on a phone account would be a second way in that skips the code.
select throws_ok(format('update auth.users set %I = %L where phone = %L', c, 'a@example.test', '201000000020'),
  'P0001', 'phone_and_email', format('a phone account cannot get an %s', c))
from unnest(array['email', 'email_change']) c;

select * from finish();
rollback;
