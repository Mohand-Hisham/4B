-- Phase 3: the service area, saved places, prices and fare quotes.
--
-- The quote-fare Edge Function asks a map service for the route. Only it can save a quote,
-- so a rider never sends a distance or a fare. A rider uses a quote by its id.

create extension if not exists postgis with schema extensions;
-- Lets the price versions rule below compare ids and times in one index.
create extension if not exists btree_gist with schema extensions;

insert into app.app_settings (key, value) values ('quote_valid_seconds', '300');

-- Tables ----------------------------------------------------------------------

create table app.service_areas (
  id uuid primary key default gen_random_uuid(),
  name_ar text not null,
  name_en text not null,
  boundary extensions.geography(MultiPolygon, 4326) not null,
  active boolean not null default false,
  created_at timestamptz not null default now()
);

create table app.pricing_rules (
  id uuid primary key default gen_random_uuid(),
  service_area_id uuid not null references app.service_areas (id) on delete restrict,
  vehicle_type text not null check (vehicle_type in ('economy', 'comfort', 'motorbike')),
  base numeric(12, 2) not null check (base >= 0),
  per_km numeric(12, 2) not null check (per_km >= 0),
  per_min numeric(12, 2) not null check (per_min >= 0),
  minimum numeric(12, 2) not null check (minimum >= 0),
  waiting_per_min numeric(12, 2) not null check (waiting_per_min >= 0),
  commission_rate numeric(5, 4) not null check (commission_rate between 0 and 1),
  effective_from timestamptz not null,
  effective_to timestamptz check (effective_to >= effective_from),
  created_at timestamptz not null default now(),
  -- Never two prices for the same vehicle at the same moment.
  constraint pricing_rules_one_at_a_time exclude using gist (
    service_area_id with =, vehicle_type with =, tstzrange(effective_from, effective_to) with &&)
);

create table app.fare_quotes (
  id uuid primary key default gen_random_uuid(),
  rider_id uuid not null references app.riders (user_id) on delete cascade,
  vehicle_type text not null check (vehicle_type in ('economy', 'comfort', 'motorbike')),
  pickup extensions.geography(Point, 4326) not null,
  destination extensions.geography(Point, 4326) not null,
  distance_m int not null check (distance_m > 0),
  duration_s int not null check (duration_s > 0),
  fare numeric(12, 2) not null check (fare >= 0),
  pricing_rule_id uuid not null references app.pricing_rules (id) on delete restrict,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null,
  used_at timestamptz
);
create index fare_quotes_rider_id_idx on app.fare_quotes (rider_id, created_at desc);
create index fare_quotes_pricing_rule_id_idx on app.fare_quotes (pricing_rule_id);

create table app.saved_places (
  id uuid primary key default gen_random_uuid(),
  rider_id uuid not null references app.riders (user_id) on delete cascade,
  kind text not null check (kind in ('home', 'work', 'other')),
  -- Only for other places. The apps name home and work in the rider's language.
  name text check (char_length(name) between 1 and 40),
  address text not null check (char_length(address) between 1 and 300),
  -- From the map service. Null when it gave none.
  place_id text check (char_length(place_id) <= 500),
  location extensions.geography(Point, 4326) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check ((kind = 'other') = (name is not null))
);
create index saved_places_rider_id_idx on app.saved_places (rider_id);
create unique index saved_places_one_home_and_work on app.saved_places (rider_id, kind) where kind <> 'other';

comment on table app.saved_places is 'Private to the rider. No staff role can read it.';

-- A price that was shown to anyone has to stay readable, so a version only ever ends.
create function private.protect_pricing_rule() returns trigger
language plpgsql set search_path = '' as $$
begin
  if to_jsonb(new) - 'effective_to' is distinct from to_jsonb(old) - 'effective_to'
    or old.effective_to <= now() or new.effective_to < now() then
    raise exception 'pricing_rule_fixed';
  end if;
  return new;
end
$$;
create trigger fixed before update on app.pricing_rules
  for each row execute function private.protect_pricing_rule();

-- A quote is used once, and nothing else about it changes.
create function private.protect_quote() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.used_at is not null or new.used_at is null
    or to_jsonb(new) - 'used_at' is distinct from to_jsonb(old) - 'used_at' then
    raise exception 'quote_fixed';
  end if;
  return new;
end
$$;
create trigger fixed before update on app.fare_quotes
  for each row execute function private.protect_quote();

-- RLS -------------------------------------------------------------------------

alter table app.service_areas enable row level security;
alter table app.pricing_rules enable row level security;
alter table app.fare_quotes enable row level security;
alter table app.saved_places enable row level security;

create policy read on app.service_areas for select to authenticated
  using ((select private.staff_role()) is not null);
create policy read on app.pricing_rules for select to authenticated
  using ((select private.staff_role()) is not null);
create policy read on app.fare_quotes for select to authenticated
  using (rider_id = (select private.current_user_id())
    or (select private.staff_role()) in ('support', 'super_admin'));
create policy read on app.saved_places for select to authenticated
  using (rider_id = (select private.current_user_id()));
grant select on app.service_areas, app.pricing_rules, app.fare_quotes, app.saved_places to authenticated;

-- Amounts ---------------------------------------------------------------------

-- The formulas in ARCHITECTURE.md section 6. round() on numeric goes away from zero at a
-- half. Seconds are multiplied before they are divided, so a half stays exact.

create function private.fare(
  base numeric, per_km numeric, per_min numeric, minimum numeric, distance_m int, duration_s int
) returns numeric
language sql immutable set search_path = '' as $$
  select round(greatest(minimum, base + distance_m * per_km / 1000 + duration_s * per_min / 60))
$$;

create function private.waiting_fee(waited_s int, free_s int, per_min numeric) returns numeric
language sql immutable set search_path = '' as $$
  select round(greatest(waited_s - free_s, 0) * per_min / 60)
$$;

create function private.promo_discount(kind text, value numeric, max_discount numeric, fare numeric)
returns numeric
language sql immutable set search_path = '' as $$
  -- least() skips nulls, so an unknown kind or a missing value has to be 0 and not null.
  select greatest(0, floor(least(fare, max_discount,
    coalesce(case kind when 'percent' then fare * value / 100 when 'fixed' then value end, 0))))
$$;

create function private.trip_amounts(fare numeric, waiting_fee numeric, discount numeric, commission_rate numeric)
returns jsonb
language sql immutable set search_path = '' as $$
  select jsonb_build_object(
    'gross', gross::numeric(12, 2)::text,
    'total_due', (gross - discount)::numeric(12, 2)::text,
    'commission', commission::text,
    'driver_net', (gross - commission)::numeric(12, 2)::text)
  from (select fare + waiting_fee as gross) g,
    lateral (select round(gross * commission_rate, 2)::numeric(12, 2) as commission) c
$$;

-- Helpers ---------------------------------------------------------------------

create function private.require_rider(p_user_id uuid) returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare
  rider_status text;
begin
  select status into rider_status from app.riders where user_id = p_user_id;
  if rider_status is null then
    raise exception 'not_a_rider';
  elsif rider_status <> 'active' then
    raise exception 'account_suspended';
  end if;
  return p_user_id;
end
$$;

-- A comparison with NaN or null is not true, so both are refused.
create function private.make_point(lat double precision, lon double precision) returns extensions.geography
language plpgsql immutable set search_path = '' as $$
begin
  if (lat between -90 and 90 and lon between -180 and 180) is not true then
    raise exception 'invalid_input';
  end if;
  return extensions.st_setsrid(extensions.st_makepoint(lon, lat), 4326)::extensions.geography;
end
$$;

create function private.area_at(p_point extensions.geography) returns uuid
language sql stable security definer set search_path = '' as $$
  select id from app.service_areas
  where active and extensions.st_covers(boundary::extensions.geometry, p_point::extensions.geometry)
  order by id limit 1
$$;

-- Places ----------------------------------------------------------------------

-- Called by the places-search Edge Function, as the rider, before it asks the map service.
create function private.start_place_search() returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
begin
  perform private.use_rate_limit(uid, 'place_search', 60, interval '10 minutes');
  perform private.use_rate_limit(uid, 'place_search_day', 300, interval '1 day');
end
$$;

-- Says for each point whether 4B works there.
create function private.points_in_area(p_points jsonb) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  point jsonb;
  answer jsonb := '[]';
begin
  perform private.require_rider(private.require_user());
  if p_points is null or jsonb_typeof(p_points) <> 'array' or jsonb_array_length(p_points) > 20 then
    raise exception 'invalid_input';
  end if;
  for point in select * from jsonb_array_elements(p_points) loop
    if jsonb_typeof(point -> 'lat') is distinct from 'number'
      or jsonb_typeof(point -> 'lon') is distinct from 'number'
      or abs((point ->> 'lat')::numeric) > 90 or abs((point ->> 'lon')::numeric) > 180 then
      raise exception 'invalid_input';
    end if;
    answer := answer || to_jsonb(private.area_at(private.make_point(
      (point ->> 'lat')::double precision, (point ->> 'lon')::double precision)) is not null);
  end loop;
  return answer;
end
$$;

create function private.saved_places_of(p_rider uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', s.id, 'kind', s.kind, 'name', s.name, 'address', s.address, 'place_id', s.place_id,
      'lat', extensions.st_y(s.location::extensions.geometry),
      'lon', extensions.st_x(s.location::extensions.geometry),
      'in_area', private.area_at(s.location) is not null)
    order by array_position(array['home', 'work', 'other'], s.kind), s.created_at, s.id), '[]')
  from app.saved_places s where s.rider_id = p_rider
$$;

create function private.get_saved_places() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  return private.saved_places_of(private.require_rider(private.require_user()));
end
$$;

-- Saving home or work again replaces it. Another place is new unless p_id names one.
create function private.save_place(
  p_id uuid, p_kind text, p_name text, p_address text, p_place_id text, p_lat double precision, p_lon double precision
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
  clean_name text := private.tidy_text(p_name, 1, 40);
  clean_address text := private.tidy_text(p_address, 1, 300);
  point extensions.geography := private.make_point(p_lat, p_lon);
begin
  if p_kind is null or p_kind not in ('home', 'work', 'other') or clean_address is null
    or (p_kind <> 'other' and (p_name is not null or p_id is not null))
    or char_length(p_place_id) > 500 then
    raise exception 'invalid_input';
  end if;
  if p_kind = 'other' and clean_name is null then
    raise exception 'invalid_name';
  end if;
  perform private.use_rate_limit(uid, 'place_save', 60, interval '1 hour');
  -- One change at a time, so the limit below can't be raced.
  perform from app.riders where user_id = uid for update;

  if p_id is not null then
    update app.saved_places
    set name = clean_name, address = clean_address, place_id = p_place_id, location = point, updated_at = now()
    where id = p_id and rider_id = uid and kind = 'other';
    if not found then
      raise exception 'place_not_found';
    end if;
    return private.saved_places_of(uid);
  end if;

  if p_kind <> 'other' then
    update app.saved_places
    set address = clean_address, place_id = p_place_id, location = point, updated_at = now()
    where rider_id = uid and kind = p_kind;
    if found then
      return private.saved_places_of(uid);
    end if;
  end if;
  if (select count(*) from app.saved_places where rider_id = uid) >= 20 then
    raise exception 'place_limit';
  end if;
  insert into app.saved_places (rider_id, kind, name, address, place_id, location)
  values (uid, p_kind, clean_name, clean_address, p_place_id, point);
  return private.saved_places_of(uid);
end
$$;

create function private.delete_place(p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
begin
  delete from app.saved_places where id = p_id and rider_id = uid;
  return private.saved_places_of(uid);
end
$$;

-- Quotes ----------------------------------------------------------------------

-- Refuses a trip that 4B can't make, and returns the area it starts in.
create function private.check_trip(p_pickup extensions.geography, p_destination extensions.geography) returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare
  area uuid := private.area_at(p_pickup);
begin
  if area is null then
    raise exception 'pickup_outside_area';
  end if;
  if private.area_at(p_destination) is distinct from area then
    raise exception 'destination_outside_area';
  end if;
  if extensions.st_distance(p_pickup, p_destination) < 100 then
    raise exception 'places_too_close';
  end if;
  return area;
end
$$;

-- Called by the quote-fare Edge Function, as the rider, before it asks for a route.
-- Returns the rider's id, which the function gives to save_quotes.
create function private.start_quote(
  p_pickup_lat double precision, p_pickup_lon double precision,
  p_destination_lat double precision, p_destination_lon double precision
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
begin
  perform private.check_trip(
    private.make_point(p_pickup_lat, p_pickup_lon), private.make_point(p_destination_lat, p_destination_lon));
  perform private.use_rate_limit(uid, 'fare_quote', 20, interval '10 minutes');
  perform private.use_rate_limit(uid, 'fare_quote_day', 100, interval '1 day');
  return uid;
end
$$;

-- Called only by the quote-fare Edge Function, with the route from the map service.
create function private.save_quotes(
  p_rider_id uuid,
  p_pickup_lat double precision, p_pickup_lon double precision,
  p_destination_lat double precision, p_destination_lon double precision,
  p_distance_m int, p_duration_s int
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  rider uuid := private.require_rider(p_rider_id);
  pickup_point extensions.geography := private.make_point(p_pickup_lat, p_pickup_lon);
  destination_point extensions.geography := private.make_point(p_destination_lat, p_destination_lon);
  area uuid := private.check_trip(pickup_point, destination_point);
  valid_seconds int := private.setting_int('quote_valid_seconds');
  options jsonb;
begin
  -- No trip inside one city is longer than this, so a longer one is a mistake.
  if (p_distance_m between 1 and 300000 and p_duration_s between 1 and 86400) is not true then
    raise exception 'invalid_input';
  end if;
  with saved as (
    insert into app.fare_quotes (rider_id, vehicle_type, pickup, destination, distance_m, duration_s, fare,
      pricing_rule_id, expires_at)
    select rider, r.vehicle_type, pickup_point, destination_point, p_distance_m, p_duration_s,
      private.fare(r.base, r.per_km, r.per_min, r.minimum, p_distance_m, p_duration_s),
      r.id, now() + make_interval(secs => valid_seconds)
    from app.pricing_rules r
    where r.service_area_id = area
      and r.effective_from <= now() and (r.effective_to is null or r.effective_to > now())
    returning id, vehicle_type, fare)
  select jsonb_agg(jsonb_build_object('id', s.id, 'vehicle_type', s.vehicle_type, 'fare', s.fare::text)
    order by array_position(array['economy', 'comfort', 'motorbike'], s.vehicle_type))
  into options from saved s;
  if options is null then
    raise exception 'no_prices';
  end if;
  return jsonb_build_object('options', options, 'valid_seconds', valid_seconds);
end
$$;

-- For request_trip in Phase 4, inside its transaction. No role can call it directly.
create function private.use_quote(p_id uuid) returns app.fare_quotes
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
  quote app.fare_quotes;
begin
  select * into quote from app.fare_quotes where id = p_id and rider_id = uid for update;
  if not found then
    raise exception 'quote_not_found';
  elsif quote.used_at is not null then
    raise exception 'quote_used';
  elsif quote.expires_at <= now() then
    raise exception 'quote_expired';
  end if;
  update app.fare_quotes set used_at = now() where id = p_id returning * into quote;
  return quote;
end
$$;

-- The exposed functions -------------------------------------------------------

create function api.start_place_search() returns void
language sql security invoker set search_path = ''
return private.start_place_search();

create function api.points_in_area(points jsonb) returns jsonb
language sql stable security invoker set search_path = ''
return private.points_in_area(points);

create function api.get_saved_places() returns jsonb
language sql stable security invoker set search_path = ''
return private.get_saved_places();

create function api.save_place(
  id uuid, kind text, name text, address text, place_id text, lat double precision, lon double precision
) returns jsonb
language sql security invoker set search_path = ''
return private.save_place(id, kind, name, address, place_id, lat, lon);

create function api.delete_place(id uuid) returns jsonb
language sql security invoker set search_path = ''
return private.delete_place(id);

create function api.start_quote(
  pickup_lat double precision, pickup_lon double precision,
  destination_lat double precision, destination_lon double precision
) returns uuid
language sql security invoker set search_path = ''
return private.start_quote(pickup_lat, pickup_lon, destination_lat, destination_lon);

create function api.save_quotes(
  rider_id uuid,
  pickup_lat double precision, pickup_lon double precision,
  destination_lat double precision, destination_lon double precision,
  distance_m int, duration_s int
) returns jsonb
language sql security invoker set search_path = ''
return private.save_quotes(rider_id, pickup_lat, pickup_lon, destination_lat, destination_lon, distance_m, duration_s);

grant execute on function
  api.start_place_search(), private.start_place_search(),
  api.points_in_area(jsonb), private.points_in_area(jsonb),
  api.get_saved_places(), private.get_saved_places(),
  api.save_place(uuid, text, text, text, text, double precision, double precision),
  private.save_place(uuid, text, text, text, text, double precision, double precision),
  api.delete_place(uuid), private.delete_place(uuid),
  api.start_quote(double precision, double precision, double precision, double precision),
  private.start_quote(double precision, double precision, double precision, double precision)
  to authenticated;
grant execute on function
  api.save_quotes(uuid, double precision, double precision, double precision, double precision, int, int),
  private.save_quotes(uuid, double precision, double precision, double precision, double precision, int, int)
  to service_role;
