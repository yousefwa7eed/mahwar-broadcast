-- 20261120225717 — فئات (trims) سيارات الخدمة — الدفعة الأولى
--
-- الجزء الثاني من بذور مكتبة سيارات الخدمة؛ مخرجات مولّد الكتالوج حرفيًا.
-- تشمل فئات تويوتا/نيسان/شيفروليه/سوزوكي/ميتسوبيشي، ومنها فئتا:
--   - "ونش" (Wrecker) على شيفروليه سي 350 — سيارة الونش المعتادة في مصر.
--   - "دفع رباعي" (4x4) على هايلكس/نافارا/إل 200/لاند كروزر 70 — سيارات
--     الإطارات والإنقاذ التي تحتاج دفعًا رباعيًا.
-- upsert آمن للتكرار على المفتاح النصي.
-- مُطبَّق على المشروع الحي كـ 20261120225717.

-- فئات الموديلات الجديدة — دفعة 1
insert into public.vehicle_trims (id, generation_id, name_ar, name_en, engine_cc, fuel, transmission, horsepower, seats, sort_order)
values
  ('toyota-hilux-2011-25d-std', 'toyota-hilux-2011', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 0),
  ('toyota-hilux-2011-25d-hl', 'toyota-hilux-2011', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 1),
  ('toyota-hilux-2011-25d-x4', 'toyota-hilux-2011', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 2),
  ('toyota-hilux-2011-28d-std', 'toyota-hilux-2011', 'ستاندرد 2.8 لتر ديزل', 'Standard 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 100),
  ('toyota-hilux-2011-28d-hl', 'toyota-hilux-2011', 'هاي لاين 2.8 لتر ديزل', 'Highline 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 101),
  ('toyota-hilux-2011-28d-x4', 'toyota-hilux-2011', 'دفع رباعي 2.8 لتر ديزل', '4x4 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 102),
  ('toyota-hilux-2016-25d-std', 'toyota-hilux-2016', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 0),
  ('toyota-hilux-2016-25d-hl', 'toyota-hilux-2016', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 1),
  ('toyota-hilux-2016-25d-x4', 'toyota-hilux-2016', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 2),
  ('toyota-hilux-2016-28d-std', 'toyota-hilux-2016', 'ستاندرد 2.8 لتر ديزل', 'Standard 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 100),
  ('toyota-hilux-2016-28d-hl', 'toyota-hilux-2016', 'هاي لاين 2.8 لتر ديزل', 'Highline 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 101),
  ('toyota-hilux-2016-28d-x4', 'toyota-hilux-2016', 'دفع رباعي 2.8 لتر ديزل', '4x4 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 102),
  ('toyota-land-cruiser-70-2007-40-std', 'toyota-land-cruiser-70-2007', 'ستاندرد 4.0 لتر', 'Standard 4.0L', 3956, 'petrol', 'automatic', 275, 5, 0),
  ('toyota-land-cruiser-70-2007-40-x4', 'toyota-land-cruiser-70-2007', 'دفع رباعي 4.0 لتر', '4x4 4.0L', 3956, 'petrol', 'automatic', 275, 5, 1),
  ('toyota-land-cruiser-70-2007-45d-std', 'toyota-land-cruiser-70-2007', 'ستاندرد 4.5 لتر V8 ديزل', 'Standard 4.5L V8 Diesel', 4461, 'diesel', 'manual', 202, 5, 100),
  ('toyota-land-cruiser-70-2007-45d-x4', 'toyota-land-cruiser-70-2007', 'دفع رباعي 4.5 لتر V8 ديزل', '4x4 4.5L V8 Diesel', 4461, 'diesel', 'manual', 202, 5, 101),
  ('toyota-hiace-2012-28d-std', 'toyota-hiace-2012', 'ستاندرد 2.8 لتر ديزل', 'Standard 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 3, 0),
  ('toyota-hiace-2012-28d-hl', 'toyota-hiace-2012', 'هاي لاين 2.8 لتر ديزل', 'Highline 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 3, 1),
  ('toyota-hiace-2012-27-std', 'toyota-hiace-2012', 'ستاندرد 2.7 لتر', 'Standard 2.7L', 2694, 'petrol', 'automatic', 166, 3, 100),
  ('toyota-hiace-2012-27-hl', 'toyota-hiace-2012', 'هاي لاين 2.7 لتر', 'Highline 2.7L', 2694, 'petrol', 'automatic', 166, 3, 101),
  ('toyota-hiace-2020-28d-std', 'toyota-hiace-2020', 'ستاندرد 2.8 لتر ديزل', 'Standard 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 3, 0),
  ('toyota-hiace-2020-28d-hl', 'toyota-hiace-2020', 'هاي لاين 2.8 لتر ديزل', 'Highline 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 3, 1),
  ('toyota-hiace-2020-27-std', 'toyota-hiace-2020', 'ستاندرد 2.7 لتر', 'Standard 2.7L', 2694, 'petrol', 'automatic', 166, 3, 100),
  ('toyota-hiace-2020-27-hl', 'toyota-hiace-2020', 'هاي لاين 2.7 لتر', 'Highline 2.7L', 2694, 'petrol', 'automatic', 166, 3, 101),
  ('nissan-navara-2015-25d-std', 'nissan-navara-2015', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 0),
  ('nissan-navara-2015-25d-hl', 'nissan-navara-2015', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 1),
  ('nissan-navara-2015-25d-x4', 'nissan-navara-2015', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 2),
  ('nissan-navara-2015-28d-std', 'nissan-navara-2015', 'ستاندرد 2.8 لتر ديزل', 'Standard 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 100),
  ('nissan-navara-2015-28d-hl', 'nissan-navara-2015', 'هاي لاين 2.8 لتر ديزل', 'Highline 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 101),
  ('nissan-navara-2015-28d-x4', 'nissan-navara-2015', 'دفع رباعي 2.8 لتر ديزل', '4x4 2.8L Diesel', 2755, 'diesel', 'automatic', 204, 5, 102),
  ('chevrolet-n300-2012-12-std', 'chevrolet-n300-2012', 'ستاندرد 1.2 لتر', 'Standard 1.2L', 1197, 'petrol', 'automatic', 82, 3, 0),
  ('chevrolet-n200-2015-12-std', 'chevrolet-n200-2015', 'ستاندرد 1.2 لتر', 'Standard 1.2L', 1197, 'petrol', 'automatic', 82, 3, 0),
  ('chevrolet-c350-2003-43-wr', 'chevrolet-c350-2003', 'ونش 4.3 لتر', 'Wrecker 4.3L', 4293, 'petrol', 'manual', 180, 5, 0),
  ('suzuki-carry-2012-12-std', 'suzuki-carry-2012', 'ستاندرد 1.2 لتر', 'Standard 1.2L', 1197, 'petrol', 'automatic', 82, 3, 0),
  ('suzuki-carry-2022-12-std', 'suzuki-carry-2022', 'ستاندرد 1.2 لتر', 'Standard 1.2L', 1197, 'petrol', 'automatic', 82, 3, 0),
  ('mitsubishi-l200-2010-24d-std', 'mitsubishi-l200-2010', 'ستاندرد 2.4 لتر ديزل', 'Standard 2.4L Diesel', 2442, 'diesel', 'manual', 150, 5, 0),
  ('mitsubishi-l200-2010-24d-hl', 'mitsubishi-l200-2010', 'هاي لاين 2.4 لتر ديزل', 'Highline 2.4L Diesel', 2442, 'diesel', 'manual', 150, 5, 1),
  ('mitsubishi-l200-2010-24d-x4', 'mitsubishi-l200-2010', 'دفع رباعي 2.4 لتر ديزل', '4x4 2.4L Diesel', 2442, 'diesel', 'manual', 150, 5, 2),
  ('mitsubishi-l200-2010-25d-std', 'mitsubishi-l200-2010', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 100),
  ('mitsubishi-l200-2010-25d-hl', 'mitsubishi-l200-2010', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 101),
  ('mitsubishi-l200-2010-25d-x4', 'mitsubishi-l200-2010', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 102),
  ('mitsubishi-l200-2020-24d-std', 'mitsubishi-l200-2020', 'ستاندرد 2.4 لتر ديزل', 'Standard 2.4L Diesel', 2442, 'diesel', 'manual', 150, 5, 0),
  ('mitsubishi-l200-2020-24d-hl', 'mitsubishi-l200-2020', 'هاي لاين 2.4 لتر ديزل', 'Highline 2.4L Diesel', 2442, 'diesel', 'manual', 150, 5, 1),
  ('mitsubishi-l200-2020-24d-x4', 'mitsubishi-l200-2020', 'دفع رباعي 2.4 لتر ديزل', '4x4 2.4L Diesel', 2442, 'diesel', 'manual', 150, 5, 2),
  ('mitsubishi-l200-2020-25d-std', 'mitsubishi-l200-2020', 'ستاندرد 2.5 لتر ديزل', 'Standard 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 100),
  ('mitsubishi-l200-2020-25d-hl', 'mitsubishi-l200-2020', 'هاي لاين 2.5 لتر ديزل', 'Highline 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 101),
  ('mitsubishi-l200-2020-25d-x4', 'mitsubishi-l200-2020', 'دفع رباعي 2.5 لتر ديزل', '4x4 2.5L Diesel', 2494, 'diesel', 'manual', 160, 5, 102),
  ('mitsubishi-canter-2010-30d-std', 'mitsubishi-canter-2010', 'ستاندرد 3.0 لتر ديزل', 'Standard 3.0L Diesel', 2987, 'diesel', 'automatic', 250, 3, 0)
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
