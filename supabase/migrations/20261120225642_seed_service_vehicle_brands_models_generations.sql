-- 20261120225642 — بذور ماركات/موديلات/أجيال مكتبة سيارات الخدمة
--
-- الجزء الأول من إضافة مكتبة سيارات الخدمة (العمود library في 20261120225236).
-- المحتوى:
--   - ماركات جديدة: فورد، إيسوزو، جاك، فوتون (بلا شعارات SVG — BrandLogo
--     يعرض الحرف الأول تلقائيًا).
--   - موديلات خدمة جديدة: لاند كروزر 70 (بيك أب)، سي 350 (ونش)، إن 200،
--     كانتر، كاري، رينجر، ترانزيت، دي ماكس، NPR، NQR، T6، إن سيريز، تونلاند.
--   - تحويل 6 موديلات قائمة إلى both (هايلكس، هاي إيس، نافارا، إل 200،
--     إن 300، سبرينتر) لأنها تُستخدم كسيارات ملاكي وسيارات خدمة معًا.
--   - أجيال كل الموديلات الجديدة/المعدّلة.
--
-- القيم مطابقة تمامًا لمخرجات supabase/seed/build_vehicle_catalog.py
-- (المولّد هو المصدر الوحيد للحقيقة)، وكل الصفوف upsert آمنة للتكرار.
-- لا تمس هذه البذور أي جدول مستخدمين أو طلبات، ولا تضيف RLS أو صلاحيات.
--
-- قُسّمت بذور الكتالوج إلى ثلاثة ترحيلات (هذا + 20261120225717 +
-- 20261120225753) لأن كتلة insert واحدة أكبر من حد أداة MCP.
-- مُطبَّق على المشروع الحي كـ 20261120225642.

-- ماركات الخدمة الجديدة
insert into public.vehicle_brands (id, name_ar, name_en, country_code, logo_asset, brand_color, is_popular, sort_order)
values
  ('ford', 'فورد', 'Ford', 'US', null, '#003478', false, 25),
  ('isuzu', 'إيسوزو', 'Isuzu', 'JP', null, '#E4002B', false, 26),
  ('jac', 'جاك', 'JAC', 'CN', null, '#1B4F9C', false, 27),
  ('foton', 'فوتون', 'Foton', 'CN', null, '#004EA2', false, 28)
on conflict (id) do update set
  name_ar = excluded.name_ar,
  name_en = excluded.name_en,
  country_code = excluded.country_code,
  logo_asset = excluded.logo_asset,
  brand_color = excluded.brand_color,
  is_popular = excluded.is_popular,
  sort_order = excluded.sort_order;

-- موديلات الخدمة + تحويل 6 موديلات إلى both
insert into public.vehicle_models (id, brand_id, name_ar, name_en, body_type, sort_order, library)
values
  ('toyota-hilux', 'toyota', 'هايلكس', 'Hilux', 'pickup', 6, 'both'),
  ('toyota-land-cruiser-70', 'toyota', 'لاند كروزر 70', 'Land Cruiser 70', 'pickup', 7, 'service'),
  ('toyota-hiace', 'toyota', 'هاي إيس', 'Hiace', 'van', 12, 'both'),
  ('nissan-navara', 'nissan', 'نافارا', 'Navara', 'pickup', 9, 'both'),
  ('chevrolet-n300', 'chevrolet', 'إن 300', 'N300', 'van', 9, 'both'),
  ('chevrolet-n200', 'chevrolet', 'إن 200', 'N200', 'van', 10, 'both'),
  ('chevrolet-c350', 'chevrolet', 'سي 350', 'C350', 'pickup', 11, 'service'),
  ('suzuki-carry', 'suzuki', 'كاري', 'Carry', 'van', 10, 'service'),
  ('mitsubishi-l200', 'mitsubishi', 'إل 200', 'L200', 'pickup', 7, 'both'),
  ('mitsubishi-canter', 'mitsubishi', 'كانتر', 'Canter', 'truck', 8, 'service'),
  ('mercedes-sprinter', 'mercedes', 'سبرينتر', 'Sprinter', 'van', 9, 'both'),
  ('ford-ranger', 'ford', 'رينجر', 'Ranger', 'pickup', 0, 'both'),
  ('ford-transit', 'ford', 'ترانزيت', 'Transit', 'van', 1, 'service'),
  ('isuzu-d-max', 'isuzu', 'دي ماكس', 'D-Max', 'pickup', 0, 'both'),
  ('isuzu-npr', 'isuzu', 'إن بي آر', 'NPR', 'truck', 1, 'service'),
  ('isuzu-nqr', 'isuzu', 'إن كيو آر', 'NQR', 'truck', 2, 'service'),
  ('jac-t6', 'jac', 'تي 6', 'T6', 'pickup', 0, 'both'),
  ('jac-n-series', 'jac', 'إن سيريز', 'N-Series', 'truck', 1, 'service'),
  ('foton-tunland', 'foton', 'تونلاند', 'Tunland', 'pickup', 0, 'both')
on conflict (id) do update set
  brand_id = excluded.brand_id,
  name_ar = excluded.name_ar,
  name_en = excluded.name_en,
  body_type = excluded.body_type,
  sort_order = excluded.sort_order,
  library = excluded.library;

-- أجيال الموديلات الجديدة
insert into public.vehicle_generations (id, model_id, year_from, year_to, name_ar, name_en, sort_order)
values
  ('toyota-hilux-2011', 'toyota-hilux', 2011, 2015, '2011 – 2015', '2011 – 2015', 2011),
  ('toyota-hilux-2016', 'toyota-hilux', 2016, 2025, '2016 – 2025', '2016 – 2025', 2016),
  ('toyota-land-cruiser-70-2007', 'toyota-land-cruiser-70', 2007, 2026, '2007 – 2026', '2007 – 2026', 2007),
  ('toyota-hiace-2012', 'toyota-hiace', 2012, 2019, '2012 – 2019', '2012 – 2019', 2012),
  ('toyota-hiace-2020', 'toyota-hiace', 2020, 2026, '2020 – 2026', '2020 – 2026', 2020),
  ('nissan-navara-2015', 'nissan-navara', 2015, 2026, '2015 – 2026', '2015 – 2026', 2015),
  ('chevrolet-n300-2012', 'chevrolet-n300', 2012, 2026, '2012 – 2026', '2012 – 2026', 2012),
  ('chevrolet-n200-2015', 'chevrolet-n200', 2015, 2026, '2015 – 2026', '2015 – 2026', 2015),
  ('chevrolet-c350-2003', 'chevrolet-c350', 2003, 2026, '2003 – 2026', '2003 – 2026', 2003),
  ('suzuki-carry-2012', 'suzuki-carry', 2012, 2021, '2012 – 2021', '2012 – 2021', 2012),
  ('suzuki-carry-2022', 'suzuki-carry', 2022, 2026, '2022 – 2026', '2022 – 2026', 2022),
  ('mitsubishi-l200-2010', 'mitsubishi-l200', 2010, 2019, '2010 – 2019', '2010 – 2019', 2010),
  ('mitsubishi-l200-2020', 'mitsubishi-l200', 2020, 2026, '2020 – 2026', '2020 – 2026', 2020),
  ('mitsubishi-canter-2010', 'mitsubishi-canter', 2010, 2021, '2010 – 2021', '2010 – 2021', 2010),
  ('mitsubishi-canter-2022', 'mitsubishi-canter', 2022, 2026, '2022 – 2026', '2022 – 2026', 2022),
  ('mercedes-sprinter-2010', 'mercedes-sprinter', 2010, 2018, '2010 – 2018', '2010 – 2018', 2010),
  ('mercedes-sprinter-2019', 'mercedes-sprinter', 2019, 2026, '2019 – 2026', '2019 – 2026', 2019),
  ('ford-ranger-2012', 'ford-ranger', 2012, 2021, '2012 – 2021', '2012 – 2021', 2012),
  ('ford-ranger-2022', 'ford-ranger', 2022, 2026, '2022 – 2026', '2022 – 2026', 2022),
  ('ford-transit-2014', 'ford-transit', 2014, 2026, '2014 – 2026', '2014 – 2026', 2014),
  ('isuzu-d-max-2012', 'isuzu-d-max', 2012, 2019, '2012 – 2019', '2012 – 2019', 2012),
  ('isuzu-d-max-2020', 'isuzu-d-max', 2020, 2026, '2020 – 2026', '2020 – 2026', 2020),
  ('isuzu-npr-2010', 'isuzu-npr', 2010, 2021, '2010 – 2021', '2010 – 2021', 2010),
  ('isuzu-npr-2022', 'isuzu-npr', 2022, 2026, '2022 – 2026', '2022 – 2026', 2022),
  ('isuzu-nqr-2010', 'isuzu-nqr', 2010, 2021, '2010 – 2021', '2010 – 2021', 2010),
  ('isuzu-nqr-2022', 'isuzu-nqr', 2022, 2026, '2022 – 2026', '2022 – 2026', 2022),
  ('jac-t6-2018', 'jac-t6', 2018, 2026, '2018 – 2026', '2018 – 2026', 2018),
  ('jac-n-series-2010', 'jac-n-series', 2010, 2026, '2010 – 2026', '2010 – 2026', 2010),
  ('foton-tunland-2015', 'foton-tunland', 2015, 2026, '2015 – 2026', '2015 – 2026', 2015)
on conflict (id) do update set
  model_id = excluded.model_id,
  year_from = excluded.year_from,
  year_to = excluded.year_to,
  name_ar = excluded.name_ar,
  name_en = excluded.name_en,
  sort_order = excluded.sort_order;
