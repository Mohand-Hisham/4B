-- SAMPLE DATA for local and staging databases. Never load it in production.
--
-- The boundary is drawn by hand around greater Cairo and the prices are invented. Real
-- ones need approval first (ROADMAP Phase 11). Loading this twice changes nothing.

insert into app.service_areas (id, name_ar, name_en, boundary, active) values (
  '4b000000-0000-4000-a000-000000000001', 'القاهرة الكبرى (تجريبي)', 'Greater Cairo (sample)',
  'SRID=4326;MULTIPOLYGON(((
    30.80 29.90, 31.10 29.90, 31.22 29.76, 31.42 29.76, 31.62 29.92, 31.78 30.00,
    31.74 30.22, 31.42 30.29, 31.20 30.21, 31.05 30.14, 30.80 30.10, 30.80 29.90)))',
  true)
on conflict do nothing;

insert into app.pricing_rules (id, service_area_id, vehicle_type, base, per_km, per_min, minimum,
  waiting_per_min, commission_rate, effective_from)
select id::uuid, '4b000000-0000-4000-a000-000000000001', vehicle_type, base, per_km, per_min, minimum,
  waiting_per_min, 0.1, '2026-12-27T00:00:00Z'
from (values
  ('4b000000-0000-4000-b000-000000000001', 'economy', 15, 5, 0.50, 30, 1),
  ('4b000000-0000-4000-b000-000000000002', 'comfort', 22, 7, 0.75, 45, 1.5),
  ('4b000000-0000-4000-b000-000000000003', 'motorbike', 8, 3, 0.25, 15, 0.5)
) sample (id, vehicle_type, base, per_km, per_min, minimum, waiting_per_min)
on conflict do nothing;
