-- =============================================================================
-- Phase D — تحليلات الوحدة الشهرية + إصلاح الجاهزية
--
-- يُطبَّق **بعد** order_offers_schema.sql (التحليلات تقرأ order_offers)، وترتيبه
-- بالنسب لـ order_offers_logic.sql غير مهم — لا توجد دالة مشتركة بينهما.
--
-- 1) get_unit_monthly_stats — رقم شهري (شهر القاهرة) لكل وحدة للمزوّد الحالي:
--    العروض اللي وصلت (auto/manual) والقبول/الرفض/الانتهاء عليها، والطلبات
--    المكتملة وإيرادها، والملغية. قراءة فقط، ومحصورة بوحدات صاحب الحساب.
--
-- 2) get_my_org — نسخة v2 من 20261124140210 مع إصلاح الجاهزية:
--    «جاهز» = **وحدة واحدة** مكتملة الشروط معًا (نشطة + سواق + تخصصات،
--    + عربية مسجلة للشركة/عربية الملك). النسخة القديمة كانت تعدّ كل شرط على
--    كل الوحدات منفصلاً، فوحدة فيها سواق بلا تخصصات + وحدة أخرى فيها تخصصات
--    بلا سواق تُعتبر «جاهزة» ولا وحدة منها تصلح للعمل فعلاً.
--    و«الناقص» يُقرأ الآن من **الوحدة الأقرب للجاهزية** (أقل نواقص) بدل بنود
--    عامة، فالبند المعروض دايماً قابل للتطبيق على وحدة معيّنة.
--
-- لا تغيير على أي بيانات. كلا الدالتين SECURITY DEFINER ومغلقتان.
-- =============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1) تحليلات الوحدة الشهرية
-- ---------------------------------------------------------------------------
create or replace function public.get_unit_monthly_stats(
  p_month text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_month    text;
  v_start    timestamptz;
  v_end      timestamptz;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from public.providers pr where pr.id = auth.uid()) then
    raise exception 'NOT_PROVIDER';
  end if;

  v_month := nullif(btrim(coalesce(p_month, '')), '');
  if v_month is null then
    v_month := to_char(now() at time zone 'Africa/Cairo', 'YYYY-MM');
  end if;
  if v_month !~ '^[0-9]{4}-(0[1-9]|1[0-2])$' then
    raise exception 'INVALID_MONTH';
  end if;

  -- حدود الشهر بتوقيت القاهرة (يتعامل مع التوقيت الصيفي المصري تلقائياً).
  v_start := (v_month || '-01 00:00')::timestamp at time zone 'Africa/Cairo';
  v_end   := ((v_month || '-01')::date + interval '1 month')::timestamp
             at time zone 'Africa/Cairo';

  return jsonb_build_object(
    'month', v_month,
    'start_at', v_start,
    'end_at', v_end,
    'units', coalesce((
      select jsonb_agg(row_data order by sort_key)
      from (
        select
          jsonb_build_object(
            'unit_id', u.id,
            'label', u.label,
            'status', u.status,
            'is_online', u.is_online,
            'driver_name', (
              select nullif(btrim(pf.full_name), '')
                from public.profiles pf
               where pf.id = u.driver_id
            ),
            'vehicle_label', nullif(btrim(concat_ws(' ',
              nullif(btrim(coalesce(u.make, '')), ''),
              nullif(btrim(coalesce(u.model, '')), '')
            )), ''),
            'offers_total', (
              select count(*) from public.order_offers f
               where f.unit_id = u.id
                 and f.created_at >= v_start and f.created_at < v_end
            ),
            'offers_auto', (
              select count(*) from public.order_offers f
               where f.unit_id = u.id and f.source = 'auto'
                 and f.created_at >= v_start and f.created_at < v_end
            ),
            'offers_manual', (
              select count(*) from public.order_offers f
               where f.unit_id = u.id and f.source = 'manual'
                 and f.created_at >= v_start and f.created_at < v_end
            ),
            'offers_accepted', (
              select count(*) from public.order_offers f
               where f.unit_id = u.id and f.status = 'accepted'
                 and coalesce(f.responded_at, f.created_at) >= v_start
                 and coalesce(f.responded_at, f.created_at) < v_end
            ),
            'offers_rejected', (
              select count(*) from public.order_offers f
               where f.unit_id = u.id and f.status = 'rejected'
                 and coalesce(f.responded_at, f.created_at) >= v_start
                 and coalesce(f.responded_at, f.created_at) < v_end
            ),
            'offers_expired', (
              select count(*) from public.order_offers f
               where f.unit_id = u.id and f.status = 'expired'
                 and coalesce(f.responded_at, f.created_at) >= v_start
                 and coalesce(f.responded_at, f.created_at) < v_end
            ),
            'orders_completed', (
              select count(*) from public.orders o
               where o.unit_id = u.id and o.status = 'completed'
                 and o.updated_at >= v_start and o.updated_at < v_end
            ),
            'revenue', (
              select coalesce(sum(o.offered_price), 0) from public.orders o
               where o.unit_id = u.id and o.status = 'completed'
                 and o.updated_at >= v_start and o.updated_at < v_end
            ),
            'orders_cancelled', (
              select count(*) from public.orders o
               where o.unit_id = u.id and o.status = 'cancelled'
                 and o.updated_at >= v_start and o.updated_at < v_end
            )
          ) as row_data,
          coalesce(u.label, u.id::text) as sort_key
        from public.provider_units u
        where u.provider_id = auth.uid()
      ) q
    ), '[]'::jsonb)
  );
end;
$function$;

revoke all on function public.get_unit_monthly_stats(text) from public, anon;
grant execute on function public.get_unit_monthly_stats(text) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2) get_my_org v2 — جاهزية = وحدة واحدة مكتملة الشروط، والنواقص من أقرب وحدة
-- ---------------------------------------------------------------------------
create or replace function public.get_my_org()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org                 public.providers;
  v_units_total         integer;
  v_units_active        integer;
  v_need_vehicle        boolean;
  v_primary_unit        uuid;
  v_best_unit           uuid;
  v_best_gaps           integer;
  v_unit_gaps           text[];
  v_missing             text[] := '{}';
  v_ready               boolean := false;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then
    raise exception 'NOT_PROVIDER';
  end if;

  v_need_vehicle := (v_org.org_type = 'company' or v_org.work_mode = 'own_vehicle');

  select count(*),
         count(*) filter (where u.status = 'active')
    into v_units_total, v_units_active
    from public.provider_units u
   where u.provider_id = v_org.id;

  select u.id into v_primary_unit
    from public.provider_units u
   where u.provider_id = v_org.id
   order by (u.status = 'active') desc, u.created_at asc
   limit 1;

  -- الوحدة الأقرب للجاهزية: أقل نواقص من بين الوحدات النشطة (المرشحات الوحيدة
  -- للظهور)، والأقدم عند التعادل حتى يبقى البند المعروض ثابتاً بين الجلبات.
  select q.unit_id, q.gaps, q.gap_count
    into v_best_unit, v_unit_gaps, v_best_gaps
    from (
      select u.id as unit_id,
             array_remove(array[
               case when u.driver_id is null then 'assign_driver' end,
               case when v_need_vehicle
                          and (u.make is null or u.model is null)
                    then 'unit_vehicle' end,
               case when not exists (
                      select 1 from public.provider_unit_specializations us
                       where us.unit_id = u.id
                    ) then 'unit_specializations' end
             ], null)::text[] as gaps,
             (
               case when u.driver_id is null then 1 else 0 end
               + case when v_need_vehicle
                           and (u.make is null or u.model is null)
                      then 1 else 0 end
               + case when not exists (
                       select 1 from public.provider_unit_specializations us
                        where us.unit_id = u.id
                     ) then 1 else 0 end
             ) as gap_count
        from public.provider_units u
       where u.provider_id = v_org.id
         and u.status = 'active'
       order by gap_count asc, u.created_at asc
       limit 1
    ) q;

  v_ready := v_best_gaps is not null and v_best_gaps = 0;

  if v_org.org_type = 'individual' and v_org.work_mode is null then
    v_missing := array_append(v_missing, 'declare_work_mode');
  end if;

  if v_units_total = 0 then
    v_missing := array_append(v_missing, 'add_unit');
  elsif v_best_unit is null then
    -- فيه وحدات لكن مفيش ولا وحدة نشطة — الوجهة واحدة في الحالتين: صفحة الوحدات.
    v_missing := array_append(
      v_missing,
      case when v_units_active = 0 then 'assign_driver' else 'unit_specializations' end
    );
  else
    v_missing := v_missing || v_unit_gaps;
  end if;

  return jsonb_build_object(
    'id', v_org.id,
    'workshop_name', v_org.workshop_name,
    'address', v_org.address,
    'latitude', v_org.latitude,
    'longitude', v_org.longitude,
    'org_type', coalesce(v_org.org_type, 'individual'),
    'org_code', v_org.org_code,
    'commercial_reg_no', v_org.commercial_reg_no,
    'dispatch_mode', coalesce(v_org.dispatch_mode, 'broadcast'),
    'pricing_mode', coalesce(v_org.pricing_mode, 'driver'),
    'support_scope', v_org.support_scope,
    'is_online', v_org.is_online,
    'work_mode', v_org.work_mode,
    'units_total', v_units_total,
    'units_active', v_units_active,
    'units_available', (
      select count(*) from public.provider_units u
       where u.provider_id = v_org.id and u.status = 'active'
         and not exists (select 1 from public.orders o where o.unit_id = u.id and o.status = 'confirmed')
    ),
    'pending_requests', (select count(*) from public.provider_join_requests r where r.provider_id = v_org.id and r.status = 'pending'),
    'services', (
      select coalesce(jsonb_agg(ps.service_type_id order by ps.service_type_id), '[]'::jsonb)
        from public.provider_specializations ps where ps.provider_id = v_org.id
    ),
    'is_ready', v_ready,
    'is_visible', (v_org.is_online and v_ready),
    'missing', to_jsonb(v_missing),
    'primary_unit_id', v_primary_unit,
    'ready_unit_id', v_best_unit
  );
end;
$function$;

revoke all on function public.get_my_org() from public, anon;
grant execute on function public.get_my_org() to authenticated, service_role;

commit;

-- =============================================================================
-- تحقق (استعلام واحد — نفّذه بعد اللصق):
--
--   select
--     p.proname,
--     pg_get_function_result(p.oid) as result
--   from pg_proc p
--   where p.pronamespace = 'public'::regnamespace
--     and p.proname in ('get_unit_monthly_stats', 'get_my_org')
--   order by p.proname;
--
--   -> صفّان: get_my_org -> jsonb ، get_unit_monthly_stats -> jsonb.
--
-- ثم نسجّل النسخة في schema_migrations بأمر لصق منفصل بعد قراءة وقت التطبيق.
-- =============================================================================
