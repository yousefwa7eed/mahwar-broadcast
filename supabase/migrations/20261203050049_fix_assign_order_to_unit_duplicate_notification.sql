-- =============================================================================
-- 20261203050049 — إسناد وحدة: لا صف إشعار «طلب جديد» مكرر لنفس السواق على نفس الطلب
-- مُطبَّق على المشروع الحي كـ 20261203050049 (لصق المالك في SQL Editor، والتحقق
-- بعد التطبيق: guard_installed=true، old_insert_gone=true).
--
-- المرض: في وضع البث (broadcast) عند إنشاء الطلب يُدرج صف `new_order` لكل
-- سواق وحدة نشطة. فإذا أسند مالك المؤسسة نفس الطلب لوحدة أحد هؤلاء السواق
-- عبر assign_order_to_unit، تُدرج الدالة صفًا ثانيًا لنفس (order_id, user_id):
--   * دفعان لنفس الطلب → إشعاران في شاشة إشعارات السواق (كارتان لطلب واحد).
--   * حدثان في order_events (المشغّل trg_notifications_record_order_event).
--   * إعادة الإسناد لنفس الوحدة تكرّر الصف في كل مرة.
--
-- العلاج: الإدراج يصبح INSERT ... SELECT ... WHERE NOT EXISTS — لا صف جديد
-- إن كان للسواق صف `new_order` بالفعل على هذا الطلب (من الإنشاء أو من إسناد
-- سابق). بقية الدالة حرفية كما في 20261121004403 بلا أي تغيير.
-- الصفوف المكررة التاريخية لا تُمسَّح هنا (لا نلمس بيانات إنتاج بلا طلب منفصل).
-- =============================================================================

begin;

create or replace function public.assign_order_to_unit(
  p_order_id uuid,
  p_unit_id  uuid
)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_order   public.orders;
  v_unit    public.provider_units;
  v_row     public.orders;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.provider_id is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_order.status not in ('pending', 'priced', 'confirmed') then
    raise exception 'ORDER_NOT_ASSIGNABLE';
  end if;
  if v_order.unit_id is not null and v_order.unit_id <> p_unit_id then
    raise exception 'ORDER_TAKEN';
  end if;

  select * into v_unit from public.provider_units
   where id = p_unit_id and provider_id = auth.uid();
  if v_unit.id is null then
    raise exception 'UNIT_NOT_FOUND';
  end if;
  if v_unit.status <> 'active' then
    raise exception 'UNIT_NOT_ACTIVE';
  end if;
  if v_unit.driver_id is null then
    raise exception 'UNIT_NO_DRIVER';
  end if;
  if exists (
    select 1 from public.orders o
     where o.unit_id = v_unit.id and o.status = 'confirmed' and o.id <> p_order_id
  ) then
    raise exception 'UNIT_BUSY';
  end if;

  begin
    update public.orders
       set unit_id = p_unit_id, updated_at = now()
     where id = p_order_id
       and unit_id is not distinct from v_order.unit_id
       and status in ('pending', 'priced', 'confirmed')
    returning * into v_row;
  exception when unique_violation then
    raise exception 'UNIT_BUSY';
  end;

  if v_row.id is null then
    raise exception 'ORDER_TAKEN';
  end if;

  -- كان إدراجًا مباشرًا لا يسأل: صف ثانٍ لنفس السواق والطلب (من إنشاء الطلب
  -- بوضع البث أو من إسناد سابق) = إشعاران وحدثان لطلب واحد.
  if v_unit.driver_id <> auth.uid() then
    insert into public.notifications (user_id, order_id, type, metadata)
    select v_unit.driver_id, p_order_id, 'new_order',
           jsonb_build_object(
             'service_type_id', v_row.service_type_id,
             'service_name', (select name_ar from public.service_types st where st.id = v_row.service_type_id)
           )
     where not exists (
       select 1 from public.notifications n
        where n.user_id = v_unit.driver_id
          and n.order_id = p_order_id
          and n.type = 'new_order'
     );
  end if;

  return v_row;
end;
$function$;

-- SQL Editor لا يسجّل النسخة في schema_migrations تلقائيًا (بخلاف CLI)؛ نسجّلها
-- داخل نفس المعاملة حتى لا يبقى تغيير حي بلا سجل. النسخة = وقت التطبيق.
insert into supabase_migrations.schema_migrations (version, name)
values (
  to_char(now() at time zone 'utc', 'YYYYMMDDHH24MISS'),
  'fix_assign_order_to_unit_duplicate_notification'
);

commit;

-- =============================================================================
-- تحقق بعد القصّ واللصق (استعلام واحد — أرسل ناتجه):
--
--   select m.version, m.name,
--     position('where not exists' in
--       pg_get_functiondef('public.assign_order_to_unit(uuid,uuid)'::regprocedure)) > 0
--                                                          as guard_installed,
--     position('values (' in
--       pg_get_functiondef('public.assign_order_to_unit(uuid,uuid)'::regprocedure)) = 0
--                                                          as old_insert_gone
--     from supabase_migrations.schema_migrations m
--    where m.name = 'fix_assign_order_to_unit_duplicate_notification'
--    order by m.version desc
--    limit 1;
--
--   -> صف واحد: version = وقت اللصق (نحو 20261203…)،
--      guard_installed = true ، old_insert_gone = true
--
-- بعدها: أنقل الملف إلى supabase/migrations/<version>_fix_assign_order_to_unit_duplicate_notification.sql
-- وأضيف نفس النسخة في supabase/migrations_live.json وأشغّل node tools/check_migrations.mjs.
--
-- (اختياري — تشخيصي فقط، لا يمسح شيئًا) تكرارات تاريخية قائمة:
--   select n.order_id, n.user_id, count(*) as dups
--     from public.notifications n
--    where n.type = 'new_order'
--    group by n.order_id, n.user_id
--   having count(*) > 1
--    order by dups desc
--    limit 20;
-- =============================================================================
