-- =============================================================================
-- driver_rls_access — قراءة السواق للطلب المسنَد لوحدته، وبلا شيء غيره
--
-- ⚠️ مسودة غير مُطبَّقة. تُطبَّق بعد order_offers_logic.sql.
--
-- لماذا:
--   مسار السواق (عرض → قبول → تتبّع → إتمام) يحتاج شاشة «تابع العميل»، وهي
--   تقرأ صف الطلب وموقعه اللحظي مباشرةً تحت RLS. السياسة القائمة تعرف المالك
--   والمعيَّن (provider_id) فقط؛ وفي المؤسسة provider_id هو المؤسسة نفسها،
--   فالسواق كان يُرفض. نوسّع القراءة إلى سائق الوحدة المرتبطة بالطلب فقط
--   (الوحدة active) — وهو بالفعل من ينفّذ الخدمة.
--
-- لماذا دالة SECURITY DEFINER بدل EXISTS مباشر:
--   provider_units مغلق تماماً أمام authenticated (RPC فقط، بلا سياسة قراءة)،
--   فأي استعلام عليه داخل سياسة يعمل بحقوق المستدعي ويفشل دائماً. الدالة
--   الضيقة هذه تتجاوز RLS لقراءة صف واحد فقط: هل أنا سائق وحدة هذا الطلب؟
--
-- ما لا يتغيّر:
--   * لا كتابة جديدة: كل كتابة تبقى عبر الدوال (update_provider_order_location
--     وprovider_complete_order) بعد توسيعهما لدور السواق.
--   * الموقع اللحظي يبقى محصوراً في confirmed، ولسائق الوحدة المعيَّنة فقط.
--   * لا توسيع لأي جدول آخر.
-- =============================================================================

create or replace function public.is_order_unit_driver(p_order_id uuid)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select exists (
    select 1
      from public.orders o
      join public.provider_units u on u.id = o.unit_id
     where o.id = p_order_id
       and u.driver_id = auth.uid()
       and u.status = 'active'
  );
$function$;

comment on function public.is_order_unit_driver(uuid) is
  'هل جلسة المستخدم الحالية هي سائق الوحدة النشطة المرتبطة بهذا الطلب؟ تُستخدم في سياسات قراءة الطلب وموقعه فقط.';

revoke all on function public.is_order_unit_driver(uuid) from public, anon;
grant execute on function public.is_order_unit_driver(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- توسيع قراءة الطلب: المالك، أو المعيَّن، أو سائق وحدته النشطة.
-- ALTER POLICY بدل DROP/CREATE حتى لا تُفقد الصياغة أو الأدوار الممنوحة.
-- -----------------------------------------------------------------------------
do $$
begin
  if exists (
    select 1
      from pg_policy p
     where p.polrelid = 'public.orders'::regclass
       and p.polname = 'Users view relevant orders'
  ) then
    execute $sql$
      alter policy "Users view relevant orders" on public.orders
        using (
          auth.uid() = car_owner_id
          or auth.uid() = provider_id
          or public.is_order_unit_driver(id)
        )
    $sql$;
  end if;

  if exists (
    select 1
      from pg_policy p
     where p.polrelid = 'public.order_live_locations'::regclass
       and p.polname = 'Participants read confirmed order live location'
  ) then
    execute $sql$
      alter policy "Participants read confirmed order live location"
        on public.order_live_locations
        using (
          exists (
            select 1
              from public.orders o
             where o.id = order_live_locations.order_id
               and (
                 o.car_owner_id = auth.uid()
                 or (
                   o.status = 'confirmed'
                   and (
                     o.provider_id = auth.uid()
                     or public.is_order_unit_driver(o.id)
                   )
                 )
               )
          )
        )
    $sql$;
  end if;
end
$$;

-- =============================================================================
-- VERIFICATION (read-only; بعد التطبيق)
-- =============================================================================
-- (a) الدالة:
-- select prosecdef, proconfig from pg_proc
--  where oid = 'public.is_order_unit_driver(uuid)'::regprocedure;
-- -- expect: true, {search_path=}
--
-- (b) نص السياستين يحوي الدالة:
-- select polname, pg_get_expr(polqual, polrelid) from pg_policy
--  where polrelid in ('public.orders'::regclass,
--                     'public.order_live_locations'::regclass);
-- -- expect: both expressions reference is_order_unit_driver
--
-- (c) كسائق وحدة نشطة: الخريطة تُحمَّل، وكغير معيَّن: الطلب غير مرئي.
