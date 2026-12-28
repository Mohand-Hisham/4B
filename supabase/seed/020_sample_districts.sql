-- SAMPLE DATA for local and staging databases. Never load it in production.
--
-- The names match the areas in the driver app. The centres are approximate and were set by
-- hand, so a place near the edge of a district can get the name of its neighbour. Loading
-- this twice changes nothing.

insert into app.districts (service_area_id, name_ar, name_en, centre)
select '4b000000-0000-4000-a000-000000000001', name_ar, name_en,
  extensions.st_setsrid(extensions.st_makepoint(lon, lat), 4326)
from (values
  ('عين شمس', 'Ain Shams', 30.131, 31.319),
  ('الدقي', 'Dokki', 30.038, 31.212),
  ('وسط البلد', 'Downtown', 30.048, 31.240),
  ('فيصل', 'Faisal', 30.013, 31.175),
  ('الجيزة', 'Giza', 30.011, 31.209),
  ('الهرم', 'Haram', 29.995, 31.160),
  ('مصر الجديدة', 'Heliopolis', 30.091, 31.322),
  ('حلوان', 'Helwan', 29.850, 31.334),
  ('المعادي', 'Maadi', 29.960, 31.257),
  ('المهندسين', 'Mohandessin', 30.056, 31.200),
  ('المقطم', 'Mokattam', 30.010, 31.303),
  ('مدينة نصر', 'Nasr City', 30.056, 31.340),
  ('القاهرة الجديدة', 'New Cairo', 30.030, 31.470),
  ('العبور', 'Obour City', 30.228, 31.479),
  ('6 أكتوبر', '6th of October', 29.938, 30.913),
  ('الشيخ زايد', 'Sheikh Zayed', 30.049, 30.976),
  ('الشروق', 'Shorouk', 30.147, 31.628),
  ('شبرا', 'Shubra', 30.080, 31.245),
  ('الزمالك', 'Zamalek', 30.056, 31.222)
) sample (name_ar, name_en, lat, lon)
on conflict do nothing;
