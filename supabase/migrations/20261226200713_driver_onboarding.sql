-- Phase 2: driver details, vehicles, documents and their review.
--
-- Every change locks the driver's row first, so a driver and a reviewer can't pass each
-- other. A reviewed row never changes again: a new version replaces it.

-- Settings --------------------------------------------------------------------

insert into app.app_settings (key, value) values
  ('driver_min_age', '21'),
  ('criminal_record_valid_months', '3'),
  ('document_warning_days', '30');

create function private.setting_int(setting text) returns int
language sql stable security definer set search_path = '' as $$
  select (value #>> '{}')::int from app.app_settings where key = setting
$$;

-- The date in Cairo. Ages and expiry dates follow it, wherever the server is.
create function private.today() returns date
language sql stable set search_path = '' as $$
  select (now() at time zone 'Africa/Cairo')::date
$$;

-- Tables ----------------------------------------------------------------------

alter table app.drivers
  add column full_name text check (char_length(full_name) between 2 and 100),
  add column date_of_birth date,
  -- The apps hold the names of these areas in both languages.
  add column area text check (area in (
    'ain_shams', 'dokki', 'downtown', 'faisal', 'giza', 'haram', 'heliopolis', 'helwan', 'maadi',
    'mohandessin', 'mokattam', 'nasr_city', 'new_cairo', 'obour', 'october', 'other', 'sheikh_zayed',
    'shorouk', 'shubra', 'zamalek')),
  add column submitted_at timestamptz,
  add column approved_at timestamptz,
  -- Why staff rejected the application or sent it back. The driver reads it.
  add column review_note text check (char_length(review_note) <= 500),
  add check ((full_name is null) = (date_of_birth is null) and (full_name is null) = (area is null));

create table app.vehicles (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references app.drivers (user_id) on delete cascade,
  type text not null check (type in ('economy', 'comfort', 'motorbike')),
  make_model text not null check (char_length(make_model) between 2 and 60),
  year smallint not null check (year between 1990 and 2100),
  colour text not null check (char_length(colour) between 2 and 30),
  plate text not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'replaced')),
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  reject_reason text check (char_length(reject_reason) <= 500),
  created_at timestamptz not null default now(),
  check (status <> 'rejected' or reject_reason is not null)
);
create index vehicles_driver_id_idx on app.vehicles (driver_id);
create index vehicles_reviewed_by_idx on app.vehicles (reviewed_by);
create unique index vehicles_one_per_driver on app.vehicles (driver_id) where status <> 'replaced';
create unique index vehicles_approved_plate on app.vehicles (plate) where status = 'approved';

create table app.driver_documents (
  id uuid primary key default gen_random_uuid(),
  driver_id uuid not null references app.drivers (user_id) on delete cascade,
  -- Only for the vehicle licence.
  vehicle_id uuid references app.vehicles (id) on delete cascade,
  kind text not null check (kind in ('national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo')),
  storage_path text not null unique,
  back_storage_path text unique,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected', 'replaced')),
  -- The criminal record shows when it was issued. Its last day follows from that.
  issued_on date,
  expires_on date,
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  reject_reason text check (char_length(reject_reason) <= 500),
  created_at timestamptz not null default now(),
  check ((kind = 'vehicle_licence') = (vehicle_id is not null)),
  check ((kind in ('national_id', 'driving_licence', 'vehicle_licence')) = (back_storage_path is not null)),
  check ((kind = 'criminal_record') = (issued_on is not null)),
  check ((kind = 'photo') = (expires_on is null)),
  check (status <> 'rejected' or reject_reason is not null)
);
create index driver_documents_driver_id_idx on app.driver_documents (driver_id);
create index driver_documents_vehicle_id_idx on app.driver_documents (vehicle_id);
create index driver_documents_reviewed_by_idx on app.driver_documents (reviewed_by);
-- An approved document stays valid while its replacement waits for review.
create unique index driver_documents_one_approved on app.driver_documents (driver_id, kind)
  where status = 'approved';
create unique index driver_documents_one_open on app.driver_documents (driver_id, kind)
  where status in ('pending', 'rejected');

create table app.rate_limits (
  subject text not null,
  action text not null,
  window_start timestamptz not null default now(),
  count int not null default 1,
  primary key (subject, action)
);

alter table app.vehicles enable row level security;
alter table app.driver_documents enable row level security;
alter table app.rate_limits enable row level security;

create policy read on app.vehicles for select to authenticated
  using (driver_id = (select private.current_user_id())
    or (select private.staff_role()) in ('operations', 'support', 'super_admin'));
create policy read on app.driver_documents for select to authenticated
  using (driver_id = (select private.current_user_id())
    or (select private.staff_role()) in ('operations', 'super_admin'));
-- rate_limits has no grant. The policy states that nobody reads it.
create policy nobody on app.rate_limits for select to authenticated using (false);
grant select on app.vehicles, app.driver_documents to authenticated;

-- Files -----------------------------------------------------------------------

-- No policy on storage.objects, so clients can't list, read, add or replace any file.
-- The document-url function signs a link for one path at a time.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('driver-documents', 'driver-documents', false, 10485760, '{image/jpeg}'),
  ('profile-photos', 'profile-photos', false, 10485760, '{image/jpeg}');

create function private.document_bucket(kind text) returns text
language sql immutable set search_path = '' as $$
  select case when kind = 'photo' then 'profile-photos' else 'driver-documents' end
$$;

-- Helpers ---------------------------------------------------------------------

-- Tidies the spaces, or returns null when the text is too short, too long, has no letter,
-- or holds a control, invisible or text-direction character that could disguise it.
create function private.tidy_text(value text, min_length int, max_length int) returns text
language sql immutable set search_path = '' as $$
  select t from (select btrim(regexp_replace(value, '\s+', ' ', 'g')) as t) tidy
  where char_length(t) between min_length and max_length
    and t !~ '[\u0001-\u001f\u007f-\u009f\u061c\u200b-\u200f\u2028-\u202e\u2060\u2066-\u2069\ufeff]'
    and t ~ '[[:alpha:]]'
$$;

-- One spelling for each Egyptian plate: 1 to 3 Arabic letters, then 1 to 4 digits.
-- Null if the text isn't a plate.
create function private.tidy_plate(value text) returns text
language sql immutable set search_path = '' as $$
  select btrim(regexp_replace(coalesce(m[1], m[4]), '(.)', '\1 ', 'g')) || ' ' || coalesce(m[2], m[3])
  from regexp_match(
    regexp_replace(translate(value, '٠١٢٣٤٥٦٧٨٩أإآىة', '0123456789ااايه'), '[\s-]', '', 'g'),
    '^(?:([ء-غف-ي]{1,3})([0-9]{1,4})|([0-9]{1,4})([ء-غف-ي]{1,3}))$') m
$$;

-- Replaces the one from the identity migration, which counted a line break as a reason.
create or replace function private.require_reason(reason text) returns text
language plpgsql immutable set search_path = '' as $$
declare
  tidy text := btrim(reason, E' \t\r\n');
begin
  if reason is null or char_length(tidy) not between 1 and 500 then
    raise exception 'reason_required';
  end if;
  return tidy;
end
$$;

create function private.use_rate_limit(p_subject uuid, p_action text, p_max int, p_window interval) returns void
language plpgsql security definer set search_path = '' as $$
declare
  used int;
begin
  insert into app.rate_limits as r (subject, action) values (p_subject::text, p_action)
  on conflict (subject, action) do update set
    count = case when r.window_start <= now() - p_window then 1 else r.count + 1 end,
    window_start = case when r.window_start <= now() - p_window then now() else r.window_start end
  returning r.count into used;
  if used > p_max then
    raise exception 'rate_limited';
  end if;
end
$$;

-- Locks and returns the caller's driver row. Only the listed statuses may continue.
create function private.lock_own_driver(variadic allowed text[]) returns app.drivers
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  driver app.drivers;
begin
  select * into driver from app.drivers where user_id = uid for update;
  if not found then
    raise exception 'not_a_driver';
  elsif driver.status = 'suspended' then
    raise exception 'account_suspended';
  elsif driver.status <> all (allowed) then
    raise exception 'invalid_state';
  end if;
  return driver;
end
$$;

-- One row for each required document, in the order the app shows them.
create function private.document_states(p_driver uuid)
returns table (kind text, state text, reject_reason text, expires_on date, changed_on date)
language sql stable security definer set search_path = '' as $$
  select k.kind,
    case
      when d.id is null then 'missing'
      when d.status = 'rejected' then d.status
      -- Staff can't approve one that expired while it waited.
      when d.expires_on < private.today() then 'expired'
      when d.status = 'pending' then d.status
      when d.expires_on <= private.today() + private.setting_int('document_warning_days') then 'expiring'
      else 'approved'
    end,
    d.reject_reason, d.expires_on,
    (coalesce(d.reviewed_at, d.created_at) at time zone 'Africa/Cairo')::date
  from unnest(array['national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo'])
    with ordinality k (kind, position)
  left join lateral (
    select * from app.driver_documents o
    where o.driver_id = p_driver and o.kind = k.kind and o.status <> 'replaced'
    -- What needs attention comes before what is settled.
    order by (o.status = 'approved') limit 1
  ) d on true
  order by k.position
$$;

-- Why a driver can't go online, or an empty array. Going online (Phase 5) must ask this.
create function private.driver_blockers(p_driver uuid) returns text[]
language sql stable security definer set search_path = '' as $$
  select array_remove(array[
    case when not exists (select from app.drivers where user_id = p_driver and status = 'approved')
      then 'not_approved' end,
    case when not exists (select from app.vehicles where driver_id = p_driver and status = 'approved')
      then 'vehicle_not_approved' end,
    case when count(d.id) < count(*) then 'document_missing' end,
    case when bool_or(d.expires_on < private.today()) then 'document_expired' end], null)
  from unnest(array['national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo']) k
  left join app.driver_documents d on d.driver_id = p_driver and d.kind = k and d.status = 'approved'
$$;

create function private.ready_to_submit(p_driver uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select from app.drivers where user_id = p_driver and full_name is not null)
    and exists (select from app.vehicles where driver_id = p_driver and status in ('pending', 'approved'))
    and not exists (select from private.document_states(p_driver) s
                    where s.state in ('missing', 'rejected', 'expired'))
$$;

-- The driver's side -----------------------------------------------------------

create function private.get_driver_setup() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  driver app.drivers;
begin
  select * into driver from app.drivers where user_id = uid;
  if not found then
    raise exception 'not_a_driver';
  end if;
  return jsonb_build_object(
    'status', driver.status,
    'review_note', driver.review_note,
    'approved_at', driver.approved_at,
    'details', case when driver.full_name is not null then jsonb_build_object(
      'full_name', driver.full_name, 'date_of_birth', driver.date_of_birth, 'area', driver.area) end,
    'vehicle', (select jsonb_build_object('type', v.type, 'make_model', v.make_model, 'year', v.year,
        'colour', v.colour, 'plate', v.plate, 'status', v.status, 'reject_reason', v.reject_reason)
      from app.vehicles v where v.driver_id = uid and v.status <> 'replaced'),
    'documents', (select jsonb_agg(jsonb_build_object('kind', s.kind, 'state', s.state,
        'reject_reason', s.reject_reason, 'expires_on', s.expires_on, 'changed_on', s.changed_on,
        'days_left', s.expires_on - private.today()))
      from private.document_states(uid) s),
    'ready_to_submit', private.ready_to_submit(uid),
    'online_blockers', to_jsonb(private.driver_blockers(uid)),
    'today', private.today(),
    'min_age', private.setting_int('driver_min_age'),
    'criminal_record_months', private.setting_int('criminal_record_valid_months'));
end
$$;

create function private.save_driver_details(p_full_name text, p_date_of_birth date, p_area text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  driver app.drivers := private.lock_own_driver('draft');
  clean_name text := private.tidy_text(p_full_name, 5, 100);
begin
  if clean_name is null or clean_name !~ ' ' then
    raise exception 'invalid_name';
  end if;
  if p_date_of_birth is null or p_date_of_birth < private.today() - interval '100 years' then
    raise exception 'invalid_date';
  end if;
  if p_date_of_birth > private.today() - make_interval(years => private.setting_int('driver_min_age')) then
    raise exception 'too_young';
  end if;
  if p_area is null then
    raise exception 'invalid_input';
  end if;
  begin
    update app.drivers set full_name = clean_name, date_of_birth = p_date_of_birth, area = p_area
    where user_id = driver.user_id;
  exception when check_violation then
    raise exception 'invalid_input';
  end;
  -- Staff compared the documents with the old name and birth date, so they check them again.
  if (driver.full_name, driver.date_of_birth) is distinct from (clean_name, p_date_of_birth) then
    update app.driver_documents d
    set status = case when exists (select from app.driver_documents o where o.driver_id = d.driver_id
        and o.kind = d.kind and o.status in ('pending', 'rejected')) then 'replaced' else 'pending' end,
      reviewed_by = null, reviewed_at = null
    where d.driver_id = driver.user_id and d.status = 'approved';
  end if;
  return private.get_driver_setup();
end
$$;

create function private.save_vehicle(p_type text, p_make_model text, p_year int, p_colour text, p_plate text)
returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  driver app.drivers := private.lock_own_driver('draft', 'submitted', 'approved');
  clean_model text := private.tidy_text(p_make_model, 2, 60);
  clean_colour text := private.tidy_text(p_colour, 2, 30);
  clean_plate text := private.tidy_plate(p_plate);
  old_vehicle app.vehicles;
  new_id uuid;
begin
  if p_type is null or p_type not in ('economy', 'comfort', 'motorbike')
    or clean_model is null or clean_colour is null then
    raise exception 'invalid_input';
  end if;
  if p_year is null or p_year not between 1990 and extract(year from private.today())::int + 1 then
    raise exception 'invalid_year';
  end if;
  if clean_plate is null then
    raise exception 'invalid_plate';
  end if;

  select * into old_vehicle from app.vehicles where driver_id = driver.user_id and status <> 'replaced';
  if old_vehicle.status in ('pending', 'approved')
    and (old_vehicle.type, old_vehicle.make_model, old_vehicle.year::int, old_vehicle.colour, old_vehicle.plate)
      = (p_type, clean_model, p_year, clean_colour, clean_plate) then
    return private.get_driver_setup();
  end if;
  perform private.use_rate_limit(driver.user_id, 'save_vehicle', 20, interval '1 hour');

  update app.vehicles set status = 'replaced' where id = old_vehicle.id;
  insert into app.vehicles (driver_id, type, make_model, year, colour, plate)
  values (driver.user_id, p_type, clean_model, p_year, clean_colour, clean_plate)
  returning id into new_id;
  -- A licence belongs to a plate. Another plate needs another licence.
  if old_vehicle.plate = clean_plate then
    update app.driver_documents set vehicle_id = new_id
    where vehicle_id = old_vehicle.id and status <> 'replaced';
  else
    update app.driver_documents set status = 'replaced'
    where vehicle_id = old_vehicle.id and status <> 'replaced';
  end if;
  return private.get_driver_setup();
end
$$;

-- Picks the path for one new file. The document-url function signs the link for it.
create function private.start_document_upload(p_kind text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  driver app.drivers := private.lock_own_driver('draft', 'submitted', 'approved');
begin
  if p_kind is null
    or p_kind not in ('national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo') then
    raise exception 'invalid_input';
  end if;
  perform private.use_rate_limit(driver.user_id, 'document_upload', 40, interval '1 hour');
  return jsonb_build_object('bucket', private.document_bucket(p_kind),
    'path', driver.user_id || '/' || gen_random_uuid());
end
$$;

-- p_date is the expiry date, or the issue date for the criminal record. A photo has none.
create function private.save_document(p_kind text, p_front_path text, p_back_path text, p_date date) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  driver app.drivers := private.lock_own_driver('draft', 'submitted', 'approved');
  two_sides boolean := p_kind in ('national_id', 'driving_licence', 'vehicle_licence');
  current_vehicle uuid;
  paths text[] := array_remove(array[p_front_path, p_back_path], null);
  last_day date := p_date;
begin
  if p_kind is null
    or p_kind not in ('national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo') then
    raise exception 'invalid_input';
  end if;
  -- The app repeats the request when the answer was lost.
  if exists (select from app.driver_documents d
             where d.driver_id = driver.user_id and d.kind = p_kind and d.status = 'pending'
               and d.storage_path = p_front_path and d.back_storage_path is not distinct from p_back_path
               and coalesce(d.issued_on, d.expires_on) is not distinct from p_date) then
    return private.get_driver_setup();
  end if;

  if p_kind = 'vehicle_licence' then
    select id into current_vehicle from app.vehicles where driver_id = driver.user_id and status <> 'replaced';
    if current_vehicle is null then
      raise exception 'vehicle_required';
    end if;
  end if;
  -- Each side is a different file that this driver uploaded and hasn't used before.
  if p_front_path is null or (p_back_path is not null) <> two_sides or p_front_path = p_back_path
    or (select count(*) from storage.objects o
        where o.bucket_id = private.document_bucket(p_kind) and o.name = any (paths)
          and split_part(o.name, '/', 1) = driver.user_id::text) <> cardinality(paths)
    or exists (select from app.driver_documents d
               where d.storage_path = any (paths) or d.back_storage_path = any (paths)) then
    raise exception 'file_missing';
  end if;
  if (p_date is null) <> (p_kind = 'photo')
    or (p_kind = 'criminal_record' and p_date > private.today())
    or (p_kind <> 'criminal_record' and p_date > private.today() + interval '15 years') then
    raise exception 'invalid_date';
  end if;
  if p_kind = 'criminal_record' then
    last_day := p_date + make_interval(months => private.setting_int('criminal_record_valid_months'));
  end if;
  if last_day < private.today() then
    raise exception 'document_expired';
  end if;

  update app.driver_documents set status = 'replaced'
  where driver_id = driver.user_id and kind = p_kind and status in ('pending', 'rejected');
  insert into app.driver_documents
    (driver_id, vehicle_id, kind, storage_path, back_storage_path, issued_on, expires_on)
  values (driver.user_id, current_vehicle, p_kind, p_front_path, p_back_path,
    case when p_kind = 'criminal_record' then p_date end, last_day);
  return private.get_driver_setup();
end
$$;

create function private.submit_onboarding() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  driver app.drivers := private.lock_own_driver('draft', 'submitted');
begin
  if driver.status = 'draft' then
    if not private.ready_to_submit(driver.user_id) then
      raise exception 'setup_incomplete';
    end if;
    update app.drivers set status = 'submitted', submitted_at = now(), review_note = null
    where user_id = driver.user_id;
  end if;
  return private.get_driver_setup();
end
$$;

-- The reviewer's side ---------------------------------------------------------

-- What staff can still decide for a driver, and since when it has waited.
create function private.open_reviews(p_driver uuid) returns table (pending bigint, waiting_since timestamptz)
language sql stable security definer set search_path = '' as $$
  select count(*), min(created_at) from (
    select created_at from app.vehicles where driver_id = p_driver and status = 'pending'
    union all
    select created_at from app.driver_documents where driver_id = p_driver and status = 'pending') items
$$;

-- Lists: 'review' needs staff, 'waiting' needs the driver, then the two final decisions.
-- A draft is private until it is sent. One that staff sent back is waiting for the driver.
-- A search looks at every application that was ever sent, so it doesn't use the filter.
create function private.admin_list_drivers(p_filter text, p_page int, p_search text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  page_size constant int := 50;
  search constant text := nullif(lower(trim(regexp_replace(p_search, '\s+', ' ', 'g'))), '');
begin
  perform private.require_staff('super_admin', 'operations');
  if p_filter is null or p_filter not in ('review', 'waiting', 'approved', 'rejected')
    or p_page is null or p_page not between 1 and 10000 or char_length(p_search) > 100 then
    raise exception 'invalid_input';
  end if;
  return (
    with listed as (
      select d.user_id, d.full_name, p.display_name, d.status, d.area, r.pending,
        coalesce(r.waiting_since, d.submitted_at) as waiting_since
      from app.drivers d join app.profiles p on p.id = d.user_id, lateral private.open_reviews(d.user_id) r
      where case when search is not null then d.submitted_at is not null
        and (strpos(lower(d.full_name), search) > 0 or strpos(lower(p.display_name), search) > 0)
      else case p_filter
        when 'approved' then d.status = 'approved'
        when 'rejected' then d.status = 'rejected'
        when 'waiting' then d.status = 'draft' and d.review_note is not null
          or d.status = 'submitted' and r.pending = 0
            and private.driver_blockers(d.user_id) <> array['not_approved']
        else d.status in ('submitted', 'approved') and (r.pending > 0
            or (d.status = 'submitted' and private.driver_blockers(d.user_id) = array['not_approved']))
      end end
    )
    select jsonb_build_object('page_size', page_size, 'total', (select count(*) from listed),
      'drivers', coalesce(jsonb_agg(to_jsonb(p) order by p.waiting_since, p.user_id), '[]'))
    from (select * from listed order by waiting_since, user_id
          limit page_size offset (p_page - 1) * page_size) p
  );
end
$$;

create function private.admin_get_driver(p_user_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations');
  driver app.drivers;
begin
  -- An application that was never sent is the driver's own business.
  select * into driver from app.drivers where user_id = p_user_id and submitted_at is not null;
  if not found then
    raise exception 'invalid_target';
  end if;
  perform private.write_audit(staff_role, 'driver.view', 'driver', p_user_id, null, null, null);
  return jsonb_build_object(
    'id', driver.user_id, 'status', driver.status, 'full_name', driver.full_name,
    'display_name', (select display_name from app.profiles where id = p_user_id),
    'date_of_birth', driver.date_of_birth, 'area', driver.area,
    'submitted_at', driver.submitted_at, 'review_note', driver.review_note,
    'vehicle', (select jsonb_build_object('id', v.id, 'type', v.type, 'make_model', v.make_model,
        'year', v.year, 'colour', v.colour, 'plate', v.plate, 'status', v.status,
        'reject_reason', v.reject_reason, 'created_at', v.created_at)
      from app.vehicles v where v.driver_id = p_user_id and v.status <> 'replaced'),
    -- Who has this plate already, so staff can sort it out.
    'plate_holder', (select other.driver_id from app.vehicles v
      join app.vehicles other on other.plate = v.plate and other.status = 'approved' and other.driver_id <> v.driver_id
      where v.driver_id = p_user_id and v.status in ('pending', 'rejected')),
    'documents', (select coalesce(jsonb_agg(jsonb_build_object('id', d.id, 'kind', d.kind,
        'status', d.status, 'has_back', d.back_storage_path is not null, 'issued_on', d.issued_on,
        'expires_on', d.expires_on, 'expired', coalesce(d.expires_on < private.today(), false),
        'reject_reason', d.reject_reason, 'created_at', d.created_at)
        order by d.status <> 'pending', d.kind, d.status), '[]')
      from app.driver_documents d where d.driver_id = p_user_id and d.status <> 'replaced'),
    'can_approve', driver.status in ('submitted', 'rejected') and driver.full_name is not null
      and private.driver_blockers(p_user_id) = array['not_approved']);
end
$$;

-- Checks a decision on a vehicle or document, and returns the reason to store.
-- approved, rejected   for one that waits
-- withdrawn            for one that was approved. It counts as rejected from then on.
-- restored             for one that was rejected. It counts as approved from then on.
create function private.check_decision(p_decision text, p_reason text) returns text
language plpgsql immutable set search_path = '' as $$
begin
  if p_decision is null or p_decision not in ('approved', 'rejected', 'withdrawn', 'restored') then
    raise exception 'invalid_input';
  end if;
  return case when p_decision <> 'approved' then private.require_reason(p_reason) end;
end
$$;

-- The status that a decision applies to.
create function private.decided_from(p_decision text) returns text
language sql immutable set search_path = '' as $$
  select case p_decision when 'withdrawn' then 'approved' when 'restored' then 'rejected' else 'pending' end
$$;

-- Locks the driver's row before a review. Drafts still change, and suspended drivers wait,
-- but staff can withdraw what a suspended driver has.
create function private.lock_reviewed_driver(p_user_id uuid, p_decision text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  driver_status text;
begin
  select status into driver_status from app.drivers where user_id = p_user_id for update;
  if not found then
    raise exception 'invalid_target';
  elsif driver_status not in ('submitted', 'approved', 'rejected')
    and not (driver_status = 'suspended' and p_decision = 'withdrawn') then
    raise exception 'invalid_state';
  end if;
end
$$;

create function private.admin_review_vehicle(p_vehicle_id uuid, p_decision text, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations');
  reason text := private.check_decision(p_decision, p_reason);
  old_status text := private.decided_from(p_decision);
  approves boolean := p_decision in ('approved', 'restored');
begin
  perform private.lock_reviewed_driver((select driver_id from app.vehicles where id = p_vehicle_id), p_decision);
  update app.vehicles
  set status = case when approves then 'approved' else 'rejected' end,
    -- Why a rejection was changed is for the audit log, not for the driver.
    reject_reason = case when not approves then reason end, reviewed_by = auth.uid(), reviewed_at = now()
  where id = p_vehicle_id and status = old_status;
  if not found then
    raise exception 'already_reviewed';
  end if;
  perform private.write_audit(staff_role, 'vehicle.review', 'vehicle', p_vehicle_id,
    jsonb_build_object('status', old_status), jsonb_build_object('status', p_decision), reason);
exception when unique_violation then
  raise exception 'plate_in_use';
end
$$;

create function private.admin_review_document(p_document_id uuid, p_decision text, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations');
  reason text := private.check_decision(p_decision, p_reason);
  old_status text := private.decided_from(p_decision);
  approves boolean := p_decision in ('approved', 'restored');
  document app.driver_documents;
begin
  perform private.lock_reviewed_driver(
    (select driver_id from app.driver_documents where id = p_document_id), p_decision);
  -- Read after the lock, so a replacement that just arrived is seen.
  select * into document from app.driver_documents where id = p_document_id;
  if document.status <> old_status then
    raise exception 'already_reviewed';
  end if;
  if approves then
    if document.expires_on < private.today() then
      raise exception 'document_expired';
    end if;
    update app.driver_documents set status = 'replaced'
    where driver_id = document.driver_id and kind = document.kind and status = 'approved';
    if document.kind = 'photo' then
      update app.profiles set photo_path = document.storage_path, updated_at = now()
      where id = document.driver_id;
    end if;
  elsif p_decision = 'withdrawn' and document.kind = 'photo' then
    update app.profiles set photo_path = null, updated_at = now() where id = document.driver_id;
  end if;
  update app.driver_documents o
  set status = case
      when approves then 'approved'
      -- A newer version that waits or was rejected takes its place.
      when p_decision = 'withdrawn' and exists (select from app.driver_documents n
        where n.driver_id = document.driver_id and n.kind = document.kind
          and n.status in ('pending', 'rejected')) then 'replaced'
      else 'rejected' end,
    reject_reason = case when not approves then reason end, reviewed_by = auth.uid(), reviewed_at = now()
  where id = p_document_id;
  perform private.write_audit(staff_role, 'document.review', 'driver_document', p_document_id,
    jsonb_build_object('status', old_status), jsonb_build_object('status', p_decision), reason);
end
$$;

-- approved   needs every part approved and in date
-- returned   back to a draft, so the driver can correct it and send it again
-- rejected   the driver can't apply again, unless staff change the decision
create function private.admin_review_driver(p_user_id uuid, p_decision text, p_reason text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations');
  old_status text;
  reason text;
begin
  if p_decision is null or p_decision not in ('approved', 'returned', 'rejected') then
    raise exception 'invalid_input';
  end if;
  select status into old_status from app.drivers where user_id = p_user_id for update;
  if not found then
    raise exception 'invalid_target';
  end if;
  if old_status not in ('submitted', 'rejected') or old_status = p_decision then
    raise exception 'invalid_state';
  end if;
  if p_decision <> 'approved' or old_status = 'rejected' then
    reason := private.require_reason(p_reason);
  end if;
  if p_decision = 'approved' and private.driver_blockers(p_user_id) <> array['not_approved'] then
    raise exception 'review_incomplete';
  end if;
  update app.drivers set
    status = case p_decision when 'returned' then 'draft' else p_decision end,
    -- An approval has nothing to explain to the driver.
    review_note = case when p_decision <> 'approved' then reason end,
    approved_at = case when p_decision = 'approved' then now() end
  where user_id = p_user_id;
  perform private.write_audit(staff_role, 'driver.review', 'driver', p_user_id,
    jsonb_build_object('status', old_status), jsonb_build_object('status', p_decision), reason);
end
$$;

-- Records the view, then says where the file is. The document-url function signs the link.
create function private.admin_open_document(p_document_id uuid, p_side text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  staff_role text := private.require_staff('super_admin', 'operations');
  file jsonb;
begin
  select jsonb_build_object('bucket', private.document_bucket(d.kind),
      'path', case p_side when 'front' then d.storage_path when 'back' then d.back_storage_path end)
  into file from app.driver_documents d join app.drivers p on p.user_id = d.driver_id
  where d.id = p_document_id and d.status <> 'replaced' and p.submitted_at is not null;
  if file ->> 'path' is null then
    raise exception 'invalid_target';
  end if;
  perform private.write_audit(staff_role, 'document.open', 'driver_document', p_document_id, null,
    jsonb_build_object('side', p_side), null);
  return file;
end
$$;

-- The exposed functions -------------------------------------------------------

create function api.get_driver_setup() returns jsonb
language sql stable security invoker set search_path = ''
return private.get_driver_setup();

create function api.save_driver_details(full_name text, date_of_birth date, area text) returns jsonb
language sql security invoker set search_path = ''
return private.save_driver_details(full_name, date_of_birth, area);

create function api.save_vehicle(type text, make_model text, year int, colour text, plate text) returns jsonb
language sql security invoker set search_path = ''
return private.save_vehicle(type, make_model, year, colour, plate);

create function api.start_document_upload(kind text) returns jsonb
language sql security invoker set search_path = ''
return private.start_document_upload(kind);

create function api.save_document(kind text, front_path text, back_path text, document_date date) returns jsonb
language sql security invoker set search_path = ''
return private.save_document(kind, front_path, back_path, document_date);

create function api.submit_onboarding() returns jsonb
language sql security invoker set search_path = ''
return private.submit_onboarding();

create function api.admin_list_drivers(filter text, page int, search text) returns jsonb
language sql stable security invoker set search_path = ''
return private.admin_list_drivers(filter, page, search);

create function api.admin_get_driver(user_id uuid) returns jsonb
language sql security invoker set search_path = ''
return private.admin_get_driver(user_id);

create function api.admin_review_vehicle(vehicle_id uuid, decision text, reason text) returns void
language sql security invoker set search_path = ''
return private.admin_review_vehicle(vehicle_id, decision, reason);

create function api.admin_review_document(document_id uuid, decision text, reason text) returns void
language sql security invoker set search_path = ''
return private.admin_review_document(document_id, decision, reason);

create function api.admin_review_driver(user_id uuid, decision text, reason text) returns void
language sql security invoker set search_path = ''
return private.admin_review_driver(user_id, decision, reason);

create function api.admin_open_document(document_id uuid, side text) returns jsonb
language sql security invoker set search_path = ''
return private.admin_open_document(document_id, side);

grant execute on function
  api.get_driver_setup(), private.get_driver_setup(),
  api.save_driver_details(text, date, text), private.save_driver_details(text, date, text),
  api.save_vehicle(text, text, int, text, text), private.save_vehicle(text, text, int, text, text),
  api.start_document_upload(text), private.start_document_upload(text),
  api.save_document(text, text, text, date), private.save_document(text, text, text, date),
  api.submit_onboarding(), private.submit_onboarding(),
  api.admin_list_drivers(text, int, text), private.admin_list_drivers(text, int, text),
  api.admin_get_driver(uuid), private.admin_get_driver(uuid),
  api.admin_review_vehicle(uuid, text, text), private.admin_review_vehicle(uuid, text, text),
  api.admin_review_document(uuid, text, text), private.admin_review_document(uuid, text, text),
  api.admin_review_driver(uuid, text, text), private.admin_review_driver(uuid, text, text),
  api.admin_open_document(uuid, text), private.admin_open_document(uuid, text)
  to authenticated;
