-- Phase 1: accounts, staff roles, consent and login codes.
--
-- Clients have no usage on app or private. The api functions use SQL-standard
-- bodies, which are resolved when they are created, so callers need only EXECUTE
-- on the private function behind each one. RLS is the second barrier.

-- Tables ---------------------------------------------------------------------

create table app.app_settings (
  key text primary key,
  value jsonb not null,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now()
);
create index app_settings_updated_by_idx on app.app_settings (updated_by);

-- Draft documents for testing. The real ones need legal review (ROADMAP Phase 11).
insert into app.app_settings (key, value) values
  ('terms_version', '"draft-1"'),
  ('privacy_version', '"draft-1"');

create table app.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 2 and 60),
  locale text not null check (locale in ('ar', 'en')),
  photo_path text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table app.riders (
  user_id uuid primary key references app.profiles (id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'suspended')),
  blocked_until timestamptz,
  rating_avg numeric(3, 2) check (rating_avg between 1 and 5),
  created_at timestamptz not null default now()
);

create table app.drivers (
  user_id uuid primary key references app.profiles (id) on delete cascade,
  status text not null default 'draft'
    check (status in ('draft', 'submitted', 'approved', 'rejected', 'suspended')),
  -- What to go back to when a suspension is lifted.
  suspended_from text check (suspended_from in ('draft', 'submitted', 'approved', 'rejected')),
  rating_avg numeric(3, 2) check (rating_avg between 1 and 5),
  created_at timestamptz not null default now(),
  check ((status = 'suspended') = (suspended_from is not null))
);

create table app.staff (
  user_id uuid primary key references auth.users (id) on delete restrict,
  role text not null check (role in ('super_admin', 'operations', 'support', 'finance')),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table app.consents (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete restrict,
  document text not null check (document in ('terms', 'privacy')),
  version text not null,
  accepted_at timestamptz not null default now(),
  unique (user_id, document, version)
);

create table app.audit_log (
  id bigint generated always as identity primary key,
  staff_id uuid not null references auth.users (id) on delete restrict,
  role text not null,
  action text not null,
  target_type text not null,
  target_id text not null,
  before jsonb,
  after jsonb,
  reason text,
  created_at timestamptz not null default now()
);
create index audit_log_staff_id_idx on app.audit_log (staff_id);

-- Supabase Auth has no limit on attempts per code. So the code people type is ours, with
-- limited attempts, and redeeming it reveals the separate token that Auth accepts.
-- access_token_hook refuses a token that wasn't redeemed here first, so guessing Auth's
-- token directly gains nothing. The code is hashed, and the token is encrypted with it.
create table app.login_codes (
  id bigint generated always as identity primary key,
  phone_hash bytea not null,
  code_hash text not null,
  sealed_token bytea not null,
  attempts smallint not null default 0 check (attempts between 0 and 5),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  redeemed_at timestamptz,
  -- Set when the code could not be delivered.
  discarded_at timestamptz
);
create index login_codes_phone_idx on app.login_codes (phone_hash, id desc);
create index login_codes_created_at_idx on app.login_codes (created_at);

comment on table app.login_codes is 'One-time codes. No client or staff member can read it.';

-- Append-only tables ---------------------------------------------------------

create function private.reject_change() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'append_only';
end
$$;

create trigger append_only before update or delete on app.consents
  for each row execute function private.reject_change();
create trigger append_only_truncate before truncate on app.consents
  for each statement execute function private.reject_change();
create trigger append_only before update or delete on app.audit_log
  for each row execute function private.reject_change();
create trigger append_only_truncate before truncate on app.audit_log
  for each statement execute function private.reject_change();

-- Who is calling -------------------------------------------------------------

-- The caller, or null if their session was ended. An access token stays valid for up
-- to an hour, so checking the session is what makes a revocation immediate.
create function private.current_user_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select s.user_id
  from auth.sessions s
  where s.id = nullif(auth.jwt() ->> 'session_id', '')::uuid
    and s.user_id = auth.uid()
    and (s.not_after is null or s.not_after > now())
$$;

-- The caller's staff role, or null without an active role and an MFA session.
create function private.staff_role() returns text
language sql stable security definer set search_path = '' as $$
  select s.role
  from app.staff s
  where s.user_id = private.current_user_id()
    and s.active
    and auth.jwt() ->> 'aal' = 'aal2'
$$;

create function private.require_user() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := private.current_user_id();
begin
  if uid is null then
    raise exception 'not_authenticated';
  end if;
  return uid;
end
$$;

create function private.require_staff(variadic allowed text[]) returns text
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  staff_role text := private.staff_role();
begin
  if staff_role is null and exists (select from app.staff s where s.user_id = uid and s.active) then
    raise exception 'mfa_required';
  end if;
  if staff_role is null or staff_role <> all (allowed) then
    raise exception 'not_allowed';
  end if;
  return staff_role;
end
$$;

-- RLS ------------------------------------------------------------------------

alter table app.app_settings enable row level security;
alter table app.profiles enable row level security;
alter table app.riders enable row level security;
alter table app.drivers enable row level security;
alter table app.staff enable row level security;
alter table app.consents enable row level security;
alter table app.audit_log enable row level security;
alter table app.login_codes enable row level security;

create policy read on app.app_settings for select to authenticated
  using ((select private.staff_role()) is not null);
create policy read on app.profiles for select to authenticated
  using (id = (select private.current_user_id())
    or (select private.staff_role()) in ('operations', 'support', 'super_admin'));
create policy read on app.riders for select to authenticated
  using (user_id = (select private.current_user_id())
    or (select private.staff_role()) in ('operations', 'support', 'super_admin'));
create policy read on app.drivers for select to authenticated
  using (user_id = (select private.current_user_id())
    or (select private.staff_role()) is not null);
create policy read on app.staff for select to authenticated
  using ((select private.staff_role()) = 'super_admin'
    or (user_id = (select private.current_user_id()) and (select private.staff_role()) is not null));
create policy read on app.consents for select to authenticated
  using (user_id = (select private.current_user_id())
    or (select private.staff_role()) in ('support', 'super_admin'));
create policy read on app.audit_log for select to authenticated
  using ((select private.staff_role()) = 'super_admin');
-- login_codes has no grant. The policy states that nobody reads it.
create policy nobody on app.login_codes for select to authenticated using (false);

grant select on app.app_settings, app.profiles, app.riders, app.drivers, app.staff,
  app.consents, app.audit_log to authenticated;
grant execute on function private.current_user_id(), private.staff_role() to authenticated;

-- Accounts -------------------------------------------------------------------

create function private.document_version(document text) returns text
language sql stable security definer set search_path = '' as $$
  select value #>> '{}' from app.app_settings where key = document || '_version'
$$;

create function private.get_account() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
begin
  return (
    select jsonb_build_object(
      'display_name', p.display_name,
      'locale', p.locale,
      'rider_status', r.status,
      'driver_status', d.status,
      'consent_required', exists (
        select from unnest(array['terms', 'privacy']) doc
        where not exists (
          select from app.consents c
          where c.user_id = uid and c.document = doc and c.version = private.document_version(doc))),
      'terms_version', private.document_version('terms'),
      'privacy_version', private.document_version('privacy'))
    from (select uid as id) me
    left join app.profiles p on p.id = me.id
    left join app.riders r on r.user_id = me.id
    left join app.drivers d on d.user_id = me.id
  );
end
$$;

-- Creates or updates the profile, joins one app and records consent, all at once.
create function private.save_account(
  p_app text, p_display_name text, p_locale text, p_terms_version text, p_privacy_version text
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  clean_name text := btrim(regexp_replace(p_display_name, '\s+', ' ', 'g'));
begin
  if not exists (select from auth.users u where u.id = uid and u.phone is not null) then
    raise exception 'phone_required';
  end if;
  if p_app is null or p_app not in ('rider', 'driver')
    or p_locale is null or p_locale not in ('ar', 'en') then
    raise exception 'invalid_input';
  end if;
  -- Control, invisible and text-direction characters could disguise a name.
  if clean_name is null or char_length(clean_name) not between 2 and 60
    or clean_name ~ '[\u0001-\u001f\u007f-\u009f\u061c\u200b-\u200f\u2028-\u202e\u2060\u2066-\u2069\ufeff]'
    or clean_name !~ '[[:alpha:]]' then
    raise exception 'invalid_name';
  end if;
  if p_terms_version is distinct from private.document_version('terms')
    or p_privacy_version is distinct from private.document_version('privacy') then
    raise exception 'document_version_outdated';
  end if;
  if exists (select from app.riders where user_id = uid and status = 'suspended')
    or exists (select from app.drivers where user_id = uid and status = 'suspended') then
    raise exception 'account_suspended';
  end if;

  insert into app.profiles as p (id, display_name, locale)
  values (uid, clean_name, p_locale)
  on conflict (id) do update
    set display_name = excluded.display_name, locale = excluded.locale, updated_at = now();
  if p_app = 'rider' then
    insert into app.riders (user_id) values (uid) on conflict do nothing;
  else
    insert into app.drivers (user_id) values (uid) on conflict do nothing;
  end if;
  insert into app.consents (user_id, document, version)
  values (uid, 'terms', p_terms_version), (uid, 'privacy', p_privacy_version)
  on conflict do nothing;

  return private.get_account();
end
$$;

-- Staff ----------------------------------------------------------------------

create function private.admin_get_me() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations', 'support', 'finance');
begin
  return (select jsonb_build_object('role', staff_role, 'email', u.email)
          from auth.users u where u.id = auth.uid());
end
$$;

create function private.require_reason(reason text) returns text
language plpgsql immutable set search_path = '' as $$
begin
  if reason is null or char_length(btrim(reason)) not between 1 and 500 then
    raise exception 'reason_required';
  end if;
  return btrim(reason);
end
$$;

create function private.write_audit(
  p_role text, p_action text, p_target_type text, p_target uuid, p_before jsonb, p_after jsonb, p_reason text
) returns void
language sql security definer set search_path = '' as $$
  insert into app.audit_log (staff_id, role, action, target_type, target_id, before, after, reason)
  values (auth.uid(), p_role, p_action, p_target_type, p_target::text, p_before, p_after, p_reason)
$$;

create function private.admin_save_staff(p_user_id uuid, p_role text, p_active boolean, p_reason text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text;
  clean_reason text;
  old_row jsonb;
begin
  perform private.require_staff('super_admin');
  -- One change at a time, then check again. Otherwise two super admins could remove
  -- each other at the same moment and leave nobody.
  lock table app.staff in share row exclusive mode;
  staff_role := private.require_staff('super_admin');
  clean_reason := private.require_reason(p_reason);
  if p_user_id = auth.uid() then
    raise exception 'cannot_change_self';
  end if;
  if p_active is null or p_role is null
    or p_role not in ('super_admin', 'operations', 'support', 'finance') then
    raise exception 'invalid_input';
  end if;
  if not exists (select from auth.users u
                 where u.id = p_user_id and u.email is not null and u.phone is null) then
    raise exception 'invalid_target';
  end if;

  select jsonb_build_object('role', s.role, 'active', s.active) into old_row
  from app.staff s where s.user_id = p_user_id;
  insert into app.staff (user_id, role, active) values (p_user_id, p_role, p_active)
  on conflict (user_id) do update set role = excluded.role, active = excluded.active;
  if not p_active then
    delete from auth.sessions where user_id = p_user_id;
  end if;
  perform private.write_audit(staff_role, 'staff.save', 'staff', p_user_id, old_row,
    jsonb_build_object('role', p_role, 'active', p_active), clean_reason);
end
$$;

create function private.admin_set_rider_status(p_user_id uuid, p_status text, p_reason text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations', 'support');
  clean_reason text := private.require_reason(p_reason);
  old_status text;
begin
  if p_status is null or p_status not in ('active', 'suspended') then
    raise exception 'invalid_input';
  end if;
  select status into old_status from app.riders where user_id = p_user_id for update;
  if not found then
    raise exception 'invalid_target';
  end if;
  update app.riders set status = p_status where user_id = p_user_id;
  if p_status = 'suspended' then
    delete from auth.sessions where user_id = p_user_id;
  end if;
  perform private.write_audit(staff_role, 'rider.set_status', 'rider', p_user_id,
    jsonb_build_object('status', old_status), jsonb_build_object('status', p_status), clean_reason);
end
$$;

-- Only suspends and restores. Approving a driver is a Phase 2 decision with its own checks.
create function private.admin_set_driver_status(p_user_id uuid, p_status text, p_reason text)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations', 'support');
  clean_reason text := private.require_reason(p_reason);
  old_row app.drivers;
  new_status text;
begin
  if p_status is null or p_status not in ('restored', 'suspended') then
    raise exception 'invalid_input';
  end if;
  select * into old_row from app.drivers where user_id = p_user_id for update;
  if not found then
    raise exception 'invalid_target';
  end if;
  if p_status = 'suspended' then
    update app.drivers
    set suspended_from = coalesce(suspended_from, status), status = 'suspended'
    where user_id = p_user_id returning status into new_status;
    delete from auth.sessions where user_id = p_user_id;
  else
    update app.drivers
    set status = coalesce(suspended_from, status), suspended_from = null
    where user_id = p_user_id returning status into new_status;
  end if;
  perform private.write_audit(staff_role, 'driver.set_status', 'driver', p_user_id,
    jsonb_build_object('status', old_row.status), jsonb_build_object('status', new_status), clean_reason);
end
$$;

-- Login codes ----------------------------------------------------------------

create function private.is_egyptian_mobile(phone text) returns boolean
language sql immutable set search_path = '' as $$
  select coalesce(phone ~ '^201[0125][0-9]{8}$', false)
$$;

create function private.phone_hash(phone text) returns bytea
language sql immutable set search_path = '' as $$
  select sha256(convert_to(phone, 'UTF8'))
$$;

-- Called only by the send-otp Edge Function. Returns the code to deliver.
create function private.issue_login_code(p_phone text, p_token text, p_test_code text) returns text
language plpgsql security definer set search_path = '' as $$
declare
  hash bytea := private.phone_hash(p_phone);
  code text;
begin
  if not private.is_egyptian_mobile(p_phone) then
    raise exception 'phone_not_supported';
  end if;
  if p_token is null or p_token !~ '^[0-9]{6,10}$'
    or (p_test_code is not null and p_test_code !~ '^[0-9]{6}$') then
    raise exception 'invalid_input';
  end if;

  -- One request at a time for each phone, so the limit can't be raced.
  perform pg_advisory_xact_lock(hashtextextended(encode(hash, 'hex'), 0));
  delete from app.login_codes where created_at < now() - interval '1 hour';
  if (select count(*) filter (where discarded_at is null) >= 5 or count(*) >= 20
      from app.login_codes where phone_hash = hash) then
    raise exception 'rate_limited';
  end if;

  code := coalesce(p_test_code, lpad(
    ((('x' || encode(extensions.gen_random_bytes(7), 'hex'))::bit(56)::bigint) % 1000000)::text, 6, '0'));
  insert into app.login_codes (phone_hash, code_hash, sealed_token, expires_at)
  values (hash, extensions.crypt(code, extensions.gen_salt('bf', 6)),
    extensions.pgp_sym_encrypt(p_token, code), now() + interval '5 minutes');
  return code;
end
$$;

-- Called only by the send-otp Edge Function, when a code could not be delivered. The
-- code before it works again, and the failure doesn't count as one of the five requests.
create function private.discard_login_code(p_phone text, p_code text) returns void
language sql security definer set search_path = '' as $$
  update app.login_codes c set discarded_at = now()
  where c.id = (select max(l.id) from app.login_codes l where l.phone_hash = private.phone_hash(p_phone))
    and extensions.crypt(p_code, c.code_hash) = c.code_hash
$$;

-- Swaps a six-digit code for the token that Supabase Auth accepts. A failure is a
-- normal result, not an exception, because an exception would undo the attempt count.
create function private.redeem_login_code(p_phone text, p_code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  latest app.login_codes;
begin
  select * into latest from app.login_codes
  where phone_hash = private.phone_hash(p_phone) and discarded_at is null
  order by id desc limit 1
  for update;
  if not found or latest.expires_at <= now() or latest.attempts >= 5 then
    return jsonb_build_object('error', 'code_expired');
  end if;
  update app.login_codes set attempts = attempts + 1 where id = latest.id;
  if p_code is null or extensions.crypt(p_code, latest.code_hash) <> latest.code_hash then
    return jsonb_build_object('error', 'code_invalid');
  end if;
  update app.login_codes set redeemed_at = now() where id = latest.id;
  return jsonb_build_object('token', extensions.pgp_sym_decrypt(latest.sealed_token, p_code));
end
$$;

-- Supabase Auth hooks --------------------------------------------------------

-- Public sign-up is for Egyptian mobile numbers only. Staff accounts are created with
-- the admin API, which doesn't run this hook.
create function private.before_user_created_hook(event jsonb) returns jsonb
language sql stable set search_path = '' as $$
  select case
    when private.is_egyptian_mobile(event #>> '{user,phone}')
      and coalesce(event #>> '{user,email}', '') = '' then '{}'::jsonb
    else jsonb_build_object('error',
      jsonb_build_object('http_code', 403, 'message', 'phone_not_supported'))
  end
$$;

-- Decides who may receive an access token, and never adds a claim.
--   phone accounts: one-time codes only, so nobody can add a weak password later, and
--     only just after the newest code was redeemed with redeem_login_code
--   staff: password, then authenticator code, and only while active
create function private.access_token_hook(event jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := (event ->> 'user_id')::uuid;
  method text := event ->> 'authentication_method';
  user_phone text := (select u.phone from auth.users u where u.id = uid);
  is_phone boolean := user_phone is not null;
  is_staff boolean := exists (select from app.staff s where s.user_id = uid and s.active);
begin
  if (is_phone and method = 'token_refresh')
    or (is_phone and method = 'otp' and coalesce((
      select c.redeemed_at > now() - interval '2 minutes'
      from app.login_codes c
      where c.phone_hash = private.phone_hash(user_phone) and c.discarded_at is null
      order by c.id desc limit 1), false))
    or (is_staff and not is_phone and method in ('password', 'totp', 'token_refresh')) then
    return jsonb_build_object('claims', event -> 'claims');
  end if;
  return jsonb_build_object('error',
    jsonb_build_object('http_code', 403, 'message', 'sign_in_not_allowed'));
end
$$;

-- Supabase Auth lets a signed-in person add an email, and an email link would then sign
-- them in without a code. An account has a phone number or an email, never both.
create function private.reject_phone_and_email() returns trigger
language plpgsql set search_path = '' as $$
begin
  if coalesce(nullif(new.phone, ''), nullif(new.phone_change, '')) is not null
    and coalesce(nullif(new.email, ''), nullif(new.email_change, '')) is not null then
    raise exception 'phone_and_email';
  end if;
  return new;
end
$$;

create trigger one_way_to_sign_in
  before insert or update of phone, phone_change, email, email_change on auth.users
  for each row execute function private.reject_phone_and_email();

grant usage on schema private to supabase_auth_admin;
grant execute on function private.before_user_created_hook(jsonb), private.access_token_hook(jsonb),
  private.is_egyptian_mobile(text) to supabase_auth_admin;

-- The exposed functions ------------------------------------------------------

create function api.get_account() returns jsonb
language sql stable security invoker set search_path = ''
return private.get_account();

create function api.save_account(
  app text, display_name text, locale text, terms_version text, privacy_version text
) returns jsonb
language sql security invoker set search_path = ''
return private.save_account(app, display_name, locale, terms_version, privacy_version);

create function api.redeem_login_code(phone text, code text) returns jsonb
language sql security invoker set search_path = ''
return private.redeem_login_code(phone, code);

create function api.issue_login_code(phone text, token text, test_code text) returns text
language sql security invoker set search_path = ''
return private.issue_login_code(phone, token, test_code);

create function api.discard_login_code(phone text, code text) returns void
language sql security invoker set search_path = ''
return private.discard_login_code(phone, code);

create function api.admin_get_me() returns jsonb
language sql stable security invoker set search_path = ''
return private.admin_get_me();

create function api.admin_save_staff(user_id uuid, role text, active boolean, reason text) returns void
language sql security invoker set search_path = ''
return private.admin_save_staff(user_id, role, active, reason);

create function api.admin_set_rider_status(user_id uuid, status text, reason text) returns void
language sql security invoker set search_path = ''
return private.admin_set_rider_status(user_id, status, reason);

create function api.admin_set_driver_status(user_id uuid, status text, reason text) returns void
language sql security invoker set search_path = ''
return private.admin_set_driver_status(user_id, status, reason);

grant execute on function
  api.get_account(), private.get_account(),
  api.save_account(text, text, text, text, text), private.save_account(text, text, text, text, text),
  api.admin_get_me(), private.admin_get_me(),
  api.admin_save_staff(uuid, text, boolean, text), private.admin_save_staff(uuid, text, boolean, text),
  api.admin_set_rider_status(uuid, text, text), private.admin_set_rider_status(uuid, text, text),
  api.admin_set_driver_status(uuid, text, text), private.admin_set_driver_status(uuid, text, text)
  to authenticated;
-- People call this before they have an account.
grant execute on function
  api.redeem_login_code(text, text), private.redeem_login_code(text, text) to anon;
grant execute on function
  api.issue_login_code(text, text, text), private.issue_login_code(text, text, text),
  api.discard_login_code(text, text), private.discard_login_code(text, text) to service_role;
