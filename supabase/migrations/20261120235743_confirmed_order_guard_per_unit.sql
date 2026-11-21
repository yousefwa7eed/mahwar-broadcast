-- 20261120235743 — نقل حارس «طلب مؤكد واحد» من المزوّد إلى الوحدة
-- مُطبَّق على المشروع الحي كـ 20261120235743.
--
-- المرحلة 1/ح — تحويل حارس «طلب مؤكد واحد» من المزوّد إلى الوحدة
--
-- بعد تطبيق الدوال الوحدة-واعية (د–ز) لم يعد هناك مسار يكتب status='confirmed'
-- بلا unit_id إلا طلبات قديمة عالقة. لذلك:
--   * نُسقط الحارس القديم على provider_id (المؤسسة بعدة وحدات يجب أن تتسع
--     لطلبات مؤكدة متوازية، واحد لكل وحدة).
--   * نُبقي حارساً ضيقاً على provider_id للصفوف التي بلا وحدة فقط، حتى لا
--     يبقى أي طريق جانبي يكسر «طلب مؤكد واحد» في التاريخ القديم.
--
-- الإنتاج وقت التطبيق: صفر طلبات غير منتهية → الإسقاط بلا أثر عملي.

drop index if exists public.orders_single_confirmed_per_provider;

create unique index if not exists orders_single_confirmed_per_provider_legacy
  on public.orders (provider_id)
  where status = 'confirmed' and unit_id is null;
