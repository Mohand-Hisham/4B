-- Phase 4, after its first report: the addresses of a trip, and the districts of an area.
--
-- The driver sees the addresses only after accepting. An offer names the district of the
-- destination and how far the pickup is.

insert into app.app_settings (key, value) values ('district_within_m', '8000');

-- A district is a name and a centre. A place belongs to the nearest one, which needs no
-- borders and leaves no gaps. That is close enough for a name on an offer or in a list.
create table app.districts (
  id uuid primary key default gen_random_uuid(),
  service_area_id uuid not null references app.service_areas (id) on delete cascade,
  name_ar text not null,
  name_en text not null,
  centre extensions.geography(Point, 4326) not null,
  created_at timestamptz not null default now(),
  unique (service_area_id, name_en),
  unique (service_area_id, name_ar)
);
alter table app.districts enable row level security;
create policy read on app.districts for select to authenticated
  using ((select private.staff_role()) is not null);
grant select on app.districts to authenticated;

alter table app.trips
  add column pickup_address text check (char_length(pickup_address) between 1 and 300),
  add column destination_address text check (char_length(destination_address) between 1 and 300),
  add column pickup_district_id uuid references app.districts (id) on delete set null,
  add column destination_district_id uuid references app.districts (id) on delete set null;
create index trips_pickup_district_id_idx on app.trips (pickup_district_id);
create index trips_destination_district_id_idx on app.trips (destination_district_id);

-- The nearest district of the area, or null when none is near.
create function private.district_at(p_area uuid, p_point extensions.geography) returns uuid
language sql stable security definer set search_path = '' as $$
  select id from app.districts
  where service_area_id = p_area
    and extensions.st_dwithin(centre, p_point, private.setting_int('district_within_m'))
  order by extensions.st_distance(centre, p_point), id limit 1
$$;

-- No app calls the earlier version yet, so it is replaced and not kept.
drop function api.request_trip(uuid, uuid);
drop function private.request_trip(uuid, uuid);

-- The addresses come from the app, which has them from places-search. They are only shown:
-- the points in the quote decide where the trip goes and what it costs.
create function private.request_trip(
  p_quote_id uuid, p_pickup_address text, p_destination_address text, p_key uuid
) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_rider(private.require_user());
  saved jsonb := private.claim_key(uid, 'request_trip', p_key, jsonb_build_object('quote_id', p_quote_id,
    'pickup_address', p_pickup_address, 'destination_address', p_destination_address));
  clean_pickup text := private.tidy_text(p_pickup_address, 1, 300);
  clean_destination text := private.tidy_text(p_destination_address, 1, 300);
  quote app.fare_quotes;
  trip app.trips;
begin
  if saved is not null then
    return saved;
  end if;
  -- A pin can have no address. One that was given must be readable.
  if (clean_pickup is null and p_pickup_address is not null)
    or (clean_destination is null and p_destination_address is not null) then
    raise exception 'invalid_input';
  end if;
  perform private.use_rate_limit(uid, 'trip_request', 5, interval '10 minutes');
  if exists (select from app.trips where rider_id = uid
             and status in ('searching', 'accepted', 'arrived', 'in_progress')) then
    raise exception 'trip_active';
  end if;
  quote := private.use_quote(p_quote_id);
  begin
    insert into app.trips (rider_id, quote_id, vehicle_type, pickup, destination, distance_m, duration_s,
      pickup_area_id, destination_area_id, pickup_district_id, destination_district_id,
      pickup_address, destination_address, fare, waiting_per_min, commission_rate)
    -- A quote is only given when both ends are in the area of its price.
    select uid, quote.id, quote.vehicle_type, quote.pickup, quote.destination, quote.distance_m, quote.duration_s,
      r.service_area_id, r.service_area_id, private.district_at(r.service_area_id, quote.pickup),
      private.district_at(r.service_area_id, quote.destination), clean_pickup, clean_destination, quote.fare, r.waiting_per_min, r.commission_rate
    from app.pricing_rules r where r.id = quote.pricing_rule_id
    returning * into trip;
  exception when unique_violation then
    raise exception 'trip_active';
  end;
  -- After the insert, which waits for a cancellation that is still being saved.
  if exists (select from app.riders where user_id = uid and blocked_until > now()) then
    raise exception 'rider_blocked';
  end if;
  insert into app.trip_events (trip_id, to_status, actor_id, actor_role) values (trip.id, trip.status, uid, 'rider');
  perform private.dispatch_trip(trip.id);
  return private.save_answer(uid, 'request_trip', p_key, private.trip_answer(trip));
end
$$;

create function api.request_trip(
  quote_id uuid, pickup_address text, destination_address text, idempotency_key uuid
) returns jsonb
language sql security invoker set search_path = ''
return private.request_trip(quote_id, pickup_address, destination_address, idempotency_key);

grant execute on function
  api.request_trip(uuid, text, text, uuid), private.request_trip(uuid, text, text, uuid)
  to authenticated;

create or replace function private.get_active_trip(p_app text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  uid uuid;
  t app.trips;
  shown jsonb;
begin
  if p_app = 'rider' then
    uid := private.require_rider(private.require_user());
    select * into t from app.trips where rider_id = uid
      and status in ('searching', 'accepted', 'arrived', 'in_progress');
  elsif p_app = 'driver' then
    uid := private.require_driver();
    select * into t from app.trips where driver_id = uid and status in ('accepted', 'arrived', 'in_progress');
  else
    raise exception 'invalid_input';
  end if;

  if t.id is not null then
    shown := jsonb_build_object('id', t.id, 'status', t.status, 'assignment_no', t.assignment_no,
      'redispatch_count', t.redispatch_count, 'vehicle_type', t.vehicle_type, 'distance_m', t.distance_m,
      'pickup', private.point_json(t.pickup) || jsonb_build_object('address', t.pickup_address),
      'destination', private.point_json(t.destination) || jsonb_build_object('address', t.destination_address),
      'fare', t.fare::text, 'waiting_fee', t.waiting_fee::text, 'discount', t.discount::text,
      'total_due', t.total_due::text, 'accepted_at', t.accepted_at, 'arrived_at', t.arrived_at);
    if p_app = 'rider' then
      shown := shown || jsonb_build_object(
        'search_seconds_left', case when t.status = 'searching' then greatest(0, private.setting_int('search_seconds')
          - floor(extract(epoch from now() - t.searching_since))::int) end,
        'driver', (select jsonb_build_object('name', private.first_name(d.user_id), 'rating', d.rating_avg::text,
            'vehicle', jsonb_build_object('make_model', v.make_model, 'colour', v.colour, 'plate', v.plate))
          from app.drivers d join app.vehicles v on v.id = t.vehicle_id where d.user_id = t.driver_id));
    else
      shown := shown || jsonb_build_object('commission_rate', t.commission_rate::text,
        'driver_net', private.trip_amounts(t.fare, t.waiting_fee, t.discount, t.commission_rate) ->> 'driver_net',
        'rider', (select jsonb_build_object('name', private.first_name(r.user_id), 'rating', r.rating_avg::text)
          from app.riders r where r.user_id = t.rider_id));
    end if;
  end if;
  if p_app = 'rider' then
    return jsonb_build_object('trip', shown);
  end if;
  return jsonb_build_object('trip', shown, 'offer', (
    select jsonb_build_object('id', o.id, 'vehicle_type', ot.vehicle_type,
      'pickup_distance_m', o.pickup_distance_m, 'distance_m', ot.distance_m,
      'destination_area', jsonb_build_object('ar', coalesce(d.name_ar, a.name_ar), 'en', coalesce(d.name_en, a.name_en)),
      'fare', ot.fare::text, 'commission_rate', ot.commission_rate::text,
      'driver_net', private.trip_amounts(ot.fare, 0, ot.discount, ot.commission_rate) ->> 'driver_net',
      'seconds_left', floor(extract(epoch from o.expires_at - now()))::int)
    from app.trip_offers o join app.trips ot on ot.id = o.trip_id
      join app.service_areas a on a.id = ot.destination_area_id
      left join app.districts d on d.id = ot.destination_district_id
    where o.driver_id = uid and o.status = 'pending' and o.expires_at > now()));
end
$$;
