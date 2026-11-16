-- بند 7 (قائمة ما قبل الإطلاق): توسيع لوحة ألوان السيارة بعشرة ألوان شائعة
-- السوق المصري يستخدم هذه الألوان كثيرًا ولا يوجد لها تمثيل حاليًا، فيختار
-- المالك أقرب لون أو يتخطى الخطوة. الألوان تُقرأ من الجدول (name_ar/name_en)
-- فلا مفاتيح ترجمة جديدة في التطبيق. آمنة للتكرار: upsert على المفتاح النصي.
-- (applied as 20261116042937)

begin;

insert into public.vehicle_colors (id, name_ar, name_en, hex, sort_order)
values
  ('champagne', 'شامبانيا', 'Champagne', '#D8C8A8', 13),
  ('burgundy', 'نبيتي', 'Burgundy', '#6E1B23', 14),
  ('turquoise', 'تركواز', 'Turquoise', '#2EC4B6', 15),
  ('sky_blue', 'سماوي', 'Sky Blue', '#7EC8E3', 16),
  ('olive', 'زيتي', 'Olive', '#6B7A2F', 17),
  ('light_pink', 'وردي فاتح', 'Light Pink', '#F4C2C2', 18),
  ('bronze', 'برونزي', 'Bronze', '#A97142', 19),
  ('dark_gray', 'رمادي داكن', 'Dark Gray', '#3F4347', 20),
  ('mint', 'نعناعي', 'Mint', '#A7E3C8', 21),
  ('purple', 'أرجواني', 'Purple', '#6A4C93', 22)
on conflict (id) do update set
  name_ar = excluded.name_ar,
  name_en = excluded.name_en,
  hex = excluded.hex,
  sort_order = excluded.sort_order;

commit;
