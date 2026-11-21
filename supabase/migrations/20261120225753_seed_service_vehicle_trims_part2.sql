-- 20261120225753 — فئات (trims) سيارات الخدمة — الدفعة الثانية
--
-- الجزء الثالث والأخير من بذور مكتبة سيارات الخدمة؛ مخرجات مولّد الكتالوج
-- حرفيًا: كانتر، سبرينتر، رينجر، ترانزيت، دي ماكس، NPR، NQR، T6، إن سيريز،
-- تونلاند.
-- upsert آمن للتكرار على المفتاح النصي.
-- مُطبَّق على المشروع الحي كـ 20261120225753.

-- فئات الموديلات الجديدة — دفعة 2
insert into public.vehicle_trims (id, generation_id, name_ar, name_en, engine_cc, fuel, transmission, horsepower, seats, sort_order)
values
  ('mitsubishi-canter-2022-30d-std', 'mitsubishi-canter-2022', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 0),
  ('mercedes-sprinter-2010-20d-std', 'mercedes-sprinter-2010', 'ستاندرد 2.0 لتر ديزل', 'Standard 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 3, 0),
  ('mercedes-sprinter-2010-20d-hl', 'mercedes-sprinter-2010', 'هاي لاين 2.0 لتر ديزل', 'Highline 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 3, 1),
  ('mercedes-sprinter-2010-30d-std', 'mercedes-sprinter-2010', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 100),
  ('mercedes-sprinter-2010-30d-hl', 'mercedes-sprinter-2010', 'هاي لاين 3.0 لتر ديزل', 'Highline 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 101),
  ('mercedes-sprinter-2019-20d-std', 'mercedes-sprinter-2019', 'ستاندرد 2.0 لتر ديزل', 'Standard 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 3, 0),
  ('mercedes-sprinter-2019-20d-hl', 'mercedes-sprinter-2019', 'هاي لاين 2.0 لتر ديزل', 'Highline 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 3, 1),
  ('mercedes-sprinter-2019-30d-std', 'mercedes-sprinter-2019', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 100),
  ('mercedes-sprinter-2019-30d-hl', 'mercedes-sprinter-2019', 'هاي لاين 3.0 لتر ديزل', 'Highline 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 101),
  ('ford-ranger-2012-20d-std', 'ford-ranger-2012', 'ستاندرد 2.0 لتر ديزل', 'Standard 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 0),
  ('ford-ranger-2012-20d-hl', 'ford-ranger-2012', 'هاي لاين 2.0 لتر ديزل', 'Highline 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 1),
  ('ford-ranger-2012-20d-x4', 'ford-ranger-2012', 'دفع رباعي 2.0 لتر ديزل', '4x4 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 2),
  ('ford-ranger-2012-20-std', 'ford-ranger-2012', 'ستاندرد 2.0 لتر', 'Standard 2.0L', 1998, 'petrol', 'automatic', 165, 5, 100),
  ('ford-ranger-2012-20-hl', 'ford-ranger-2012', 'هاي لاين 2.0 لتر', 'Highline 2.0L', 1998, 'petrol', 'automatic', 165, 5, 101),
  ('ford-ranger-2012-20-x4', 'ford-ranger-2012', 'دفع رباعي 2.0 لتر', '4x4 2.0L', 1998, 'petrol', 'automatic', 165, 5, 102),
  ('ford-ranger-2022-20d-std', 'ford-ranger-2022', 'ستاندرد 2.0 لتر ديزل', 'Standard 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 0),
  ('ford-ranger-2022-20d-hl', 'ford-ranger-2022', 'هاي لاين 2.0 لتر ديزل', 'Highline 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 1),
  ('ford-ranger-2022-20d-x4', 'ford-ranger-2022', 'دفع رباعي 2.0 لتر ديزل', '4x4 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 2),
  ('ford-ranger-2022-20-std', 'ford-ranger-2022', 'ستاندرد 2.0 لتر', 'Standard 2.0L', 1998, 'petrol', 'automatic', 165, 5, 100),
  ('ford-ranger-2022-20-hl', 'ford-ranger-2022', 'هاي لاين 2.0 لتر', 'Highline 2.0L', 1998, 'petrol', 'automatic', 165, 5, 101),
  ('ford-ranger-2022-20-x4', 'ford-ranger-2022', 'دفع رباعي 2.0 لتر', '4x4 2.0L', 1998, 'petrol', 'automatic', 165, 5, 102),
  ('ford-transit-2014-22d-std', 'ford-transit-2014', 'ستاندرد 2.2 لتر ديزل', 'Standard 2.2L Diesel', 2199, 'diesel', 'automatic', 160, 3, 0),
  ('ford-transit-2014-22d-hl', 'ford-transit-2014', 'هاي لاين 2.2 لتر ديزل', 'Highline 2.2L Diesel', 2199, 'diesel', 'automatic', 160, 3, 1),
  ('isuzu-d-max-2012-25d-std', 'isuzu-d-max-2012', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 0),
  ('isuzu-d-max-2012-25d-hl', 'isuzu-d-max-2012', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 1),
  ('isuzu-d-max-2012-25d-x4', 'isuzu-d-max-2012', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 2),
  ('isuzu-d-max-2012-30d-std', 'isuzu-d-max-2012', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 5, 100),
  ('isuzu-d-max-2012-30d-hl', 'isuzu-d-max-2012', 'هاي لاين 3.0 لتر ديزل', 'Highline 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 5, 101),
  ('isuzu-d-max-2012-30d-x4', 'isuzu-d-max-2012', 'دفع رباعي 3.0 لتر ديزل', '4x4 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 5, 102),
  ('isuzu-d-max-2020-25d-std', 'isuzu-d-max-2020', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 0),
  ('isuzu-d-max-2020-25d-hl', 'isuzu-d-max-2020', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 1),
  ('isuzu-d-max-2020-25d-x4', 'isuzu-d-max-2020', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 2),
  ('isuzu-d-max-2020-30d-std', 'isuzu-d-max-2020', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 5, 100),
  ('isuzu-d-max-2020-30d-hl', 'isuzu-d-max-2020', 'هاي لاين 3.0 لتر ديزل', 'Highline 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 5, 101),
  ('isuzu-d-max-2020-30d-x4', 'isuzu-d-max-2020', 'دفع رباعي 3.0 لتر ديزل', '4x4 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 5, 102),
  ('isuzu-npr-2010-30d-std', 'isuzu-npr-2010', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 0),
  ('isuzu-npr-2022-30d-std', 'isuzu-npr-2022', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 0),
  ('isuzu-nqr-2010-30d-std', 'isuzu-nqr-2010', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 0),
  ('isuzu-nqr-2022-30d-std', 'isuzu-nqr-2022', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 0),
  ('jac-t6-2018-20d-std', 'jac-t6-2018', 'ستاندرد 2.0 لتر ديزل', 'Standard 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 0),
  ('jac-t6-2018-20d-hl', 'jac-t6-2018', 'هاي لاين 2.0 لتر ديزل', 'Highline 2.0L Diesel', 1995, 'diesel', 'automatic', 150, 5, 1),
  ('jac-t6-2018-20-std', 'jac-t6-2018', 'ستاندرد 2.0 لتر', 'Standard 2.0L', 1998, 'petrol', 'automatic', 165, 5, 100),
  ('jac-t6-2018-20-hl', 'jac-t6-2018', 'هاي لاين 2.0 لتر', 'Highline 2.0L', 1998, 'petrol', 'automatic', 165, 5, 101),
  ('jac-n-series-2010-28d-std', 'jac-n-series-2010', 'ستاندرد 2.8 لتر ديزل', 'Standard 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 3, 0),
  ('foton-tunland-2015-25d-std', 'foton-tunland-2015', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 0),
  ('foton-tunland-2015-25d-hl', 'foton-tunland-2015', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 1),
  ('foton-tunland-2015-20-std', 'foton-tunland-2015', 'ستاندرد 2.0 لتر', 'Standard 2.0L', 1998, 'petrol', 'automatic', 165, 5, 100),
  ('foton-tunland-2015-20-hl', 'foton-tunland-2015', 'هاي لاين 2.0 لتر', 'Highline 2.0L', 1998, 'petrol', 'automatic', 165, 5, 101)
on conflict (id) do update set
  generation_id = excluded.generation_id,
  name_ar = excluded.name_ar,
  name_en = excluded.name_en,
  engine_cc = excluded.engine_cc,
  fuel = excluded.fuel,
  transmission = excluded.transmission,
  horsepower = excluded.horsepower,
  seats = excluded.seats,
  sort_order = excluded.sort_order;
