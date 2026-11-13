-- =============================================================================
-- order_provider_locations — موقع المزوّد اللحظي للعميل + فرض الموقع لإتمام الطلب
-- =============================================================================
-- Applied to the live project as 20261113171644.
-- الهدف:
--   العميل يرى المسافة اللحظية بينه وبين المزوّد ووقت الوصول المتوقع حسب
--   سرعة المزوّد الفعلية. هذا الجدول هو المرآة المعاكسة لـ
--   order_live_locations: المزوّد يكتب والعميل يقرأ. الصف يُنشأ عند أول
--   تحديث من المزوّد ويُحذف تلقائياً بمجرد خروج الطلب من confirmed
--   (اكتمال/إلغاء/رفض)، مع حذف احتياطي يومي.
--
-- نموذج التهديد (لماذا هذا الشكل):
--   * موقع المزوّد أثناء التوجّه بيانات حرجة مثل موقع العميل: لا كتابة
--     مباشرة لأي دور — كل الكتابة عبر update_provider_order_location()
--     بهوية الجلسة، والقراءة بسياسة SELECT واحدة لطرفي الطلب.
--   * FORCE RLS يمنع حتى مالك الجدول من تجاوز السياسات صدفةً.
--   * الدالة لا تكشف وجود الطلب لغير المزوّد المعيَّن: نفس خطأ NOT_ASSIGNED
--     سواء وُجد الطلب أم لا.
--   * حدّ 5 ثوانٍ بين الكتابات (تجاهل صامت) يمنع الإغراق/البثّ المزدحم.
--   * منشور في supabase_realtime ليصل UPDATE حيّاً للعميل، وRLS هو الحاكم.
--
-- كذلك تُشدَّد provider_complete_order: لا إتمام بلا موقع حديث للطرفين.
--   المزوّد يشترك كل 20 ثانية أثناء الطلب، والعميل كذلك عبر
--   update_order_location. النوافذ سخية (5 دقائق للمزوّد و15 للعميل) كي لا
--   يُحبس إتمام حقيقي بسبب لحظة GPS ضعيفة، لكنها تمنع الإتمام بموقع مطفأ
--   أو تطبيق مغلق طويلاً — وهو الشرط الذي طلبه صاحب المنتج على الطرفين.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1) الجدول: صف واحد لكل طلب (المفتاح الأساسي = order_id).
-- -----------------------------------------------------------------------------
create table public.order_provider_locations (
  order_id   uuid primary key references public.orders(id) on delete cascade,
  latitude   double precision not null check (latitude between -90 and 90),
  longitude  double precision not null check (longitude between -180 and 180),
  accuracy   double precision check (accuracy is null or accuracy >= 0),
  updated_at timestamptz not null default now()
);

comment on table public.order_provider_locations is
  'الموقع اللحظي لمزوّد طلب مؤكَّد فقط. صف واحد لكل طلب، يُكتب حصراً عبر update_provider_order_location() ويُحذف تلقائياً عند خروج الطلب من confirmed.';
comment on column public.order_provider_locations.accuracy is
  'دقة القياس بالأمتار كما أرسلها جهاز المزوّد؛ NULL يعني غير معروفة.';

-- -----------------------------------------------------------------------------
-- 2) RLS مفعّلة + FORCE، وسياسة قراءة واحدة لطرفي الطلب.
-- -----------------------------------------------------------------------------
alter table public.order_provider_locations enable row level security;
alter table public.order_provider_locations force row level security;

create policy "Order participants read provider live location"
  on public.order_provider_locations
  for select
  to authenticated
  using (
    exists (
      select 1
        from public.orders o
       where o.id = order_provider_locations.order_id
         and (o.car_owner_id = auth.uid() or o.provider_id = auth.uid())
    )
  );

revoke all on table public.order_provider_locations from public, anon, authenticated;
grant select on table public.order_provider_locations to authenticated;

-- -----------------------------------------------------------------------------
-- 3) النشر في Realtime (idempotent).
-- -----------------------------------------------------------------------------
do $$
begin
  if not exists (
    select 1
      from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public'
       and tablename = 'order_provider_locations'
  ) then
    execute 'alter publication supabase_realtime add table public.order_provider_locations';
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- 4) update_provider_order_location: مسار الكتابة الوحيد.
-- -----------------------------------------------------------------------------
create or replace function public.update_provider_order_location(
  p_order_id uuid,
  p_lat double precision,
  p_lng double precision,
  p_accuracy double precision default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid    uuid := auth.uid();
  v_status public.order_status;
  v_last   timestamptz;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select o.status
    into v_status
    from public.orders o
   where o.id = p_order_id
     and o.provider_id = v_uid;

  if not found then
    raise exception 'NOT_ASSIGNED';
  end if;

  if v_status <> 'confirmed' then
    raise exception 'ORDER_NOT_ACTIVE';
  end if;

  if p_lat is null or p_lat < -90 or p_lat > 90 then
    raise exception 'INVALID_LATITUDE';
  end if;

  if p_lng is null or p_lng < -180 or p_lng > 180 then
    raise exception 'INVALID_LONGITUDE';
  end if;

  if p_accuracy is not null and p_accuracy < 0 then
    raise exception 'INVALID_ACCURACY';
  end if;

  -- حدّ المعدل: التجاهل الصامت مقصود، أحدث قيمة تصل في المحاولة التالية.
  select l.updated_at
    into v_last
    from public.order_provider_locations l
   where l.order_id = p_order_id;

  if v_last is not null and now() - v_last < interval '5 seconds' then
    return;
  end if;

  insert into public.order_provider_locations (order_id, latitude, longitude, accuracy, updated_at)
  values (p_order_id, p_lat, p_lng, p_accuracy, now())
  on conflict (order_id) do update
    set latitude   = excluded.latitude,
        longitude  = excluded.longitude,
        accuracy   = excluded.accuracy,
        updated_at = excluded.updated_at;
end;
$function$;

comment on function public.update_provider_order_location(uuid, double precision, double precision, double precision) is
  'Provider-only live-location upsert for a confirmed order. Validates ranges, silently ignores writes within 5 s of the previous one, and does not reveal order existence to non-assigned providers.';

revoke all on function public.update_provider_order_location(uuid, double precision, double precision, double precision) from public, anon;
grant execute on function public.update_provider_order_location(uuid, double precision, double precision, double precision) to authenticated;

-- -----------------------------------------------------------------------------
-- 5) تنظيف عند خروج الطلب من confirmed.
-- -----------------------------------------------------------------------------
create or replace function public.clear_order_provider_location()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  delete from public.order_provider_locations
   where order_id = new.id;
  return new;
end;
$function$;

comment on function public.clear_order_provider_location() is
  'Trigger-only: deletes the provider live-location row when an order leaves confirmed.';

revoke all on function public.clear_order_provider_location() from public, anon, authenticated;

drop trigger if exists trg_orders_clear_provider_live_location on public.orders;
create trigger trg_orders_clear_provider_live_location
  after update of status on public.orders
  for each row
  when (new.status is distinct from old.status and new.status <> 'confirmed')
  execute function public.clear_order_provider_location();

-- -----------------------------------------------------------------------------
-- 6) شبكة أمان يومية (cron) مثل order_live_locations.
-- -----------------------------------------------------------------------------
select cron.schedule(
  'purge-order-provider-locations',
  '20 4 * * *',
  $$delete from public.order_provider_locations where updated_at < now() - interval '1 day';$$
);

-- -----------------------------------------------------------------------------
-- 7) provider_complete_order — لا إتمام بلا موقع حديث للطرفين.
--    بقية الجسم مطابقة للنسخة الحالية على اللايف
--    (20261111193837_order_price_revision.sql §7).
-- -----------------------------------------------------------------------------
create or replace function public.provider_complete_order(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_service text;
  v_row public.orders;
begin
  select car_owner_id, service_type_id into v_owner, v_service
  from public.orders where id = p_order_id;

  if not exists (
    select 1 from public.orders
    where id = p_order_id and provider_id = auth.uid() and status = 'confirmed'
  ) then
    raise exception 'NOT_CONFIRMED_OR_NOT_PROVIDER';
  end if;

  -- لا إكمال قبل حسم تعديل السعر: غير كده يُقفل الطلب بالسعر القديم
  -- بينما التفاوض معلّق، ويضيع السجل.
  if exists (
    select 1 from public.order_price_revisions
    where order_id = p_order_id and status = 'pending'
  ) then
    raise exception 'PRICE_REVISION_PENDING';
  end if;

  -- الموقع شرط إتمام على المزوّد (5 دقائق) والعميل (15 دقيقة). التطبيق يرسل
  -- كل 20 ثانية في المقدمة؛ فشل الشرط يعني موقعاً مطفأً أو تطبيقاً مغلقاً
  -- طويلاً — وهو بالضبط ما نمنع الإتمام معه.
  if not exists (
    select 1 from public.order_provider_locations l
    where l.order_id = p_order_id
      and l.updated_at > now() - interval '5 minutes'
  ) then
    raise exception 'PROVIDER_LOCATION_STALE';
  end if;

  if not exists (
    select 1 from public.order_live_locations l
    where l.order_id = p_order_id
      and l.updated_at > now() - interval '15 minutes'
  ) then
    raise exception 'OWNER_LOCATION_STALE';
  end if;

  update public.orders
  set status = 'completed', updated_at = now()
  where id = p_order_id
  returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'order_completed',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service)
    )
  );

  return v_row;
end;
$$;

revoke all on function public.provider_complete_order(uuid) from public, anon;
grant execute on function public.provider_complete_order(uuid) to authenticated;

-- =============================================================================
-- VERIFICATION (read-only; تنفيذ يدوي بعد التطبيق)
-- =============================================================================
--
-- (a) الجدول والسياسات والصلاحيات:
-- select relrowsecurity, relforcerowsecurity
--   from pg_class where oid = 'public.order_provider_locations'::regclass;
-- -- expect: true, true
--
-- select polname, polcmd from pg_policy
--  where polrelid = 'public.order_provider_locations'::regclass;
-- -- expect: سياسة SELECT واحدة فقط
--
-- select grantee, privilege_type
--   from information_schema.role_table_grants
--  where table_schema = 'public' and table_name = 'order_provider_locations';
-- -- expect: authenticated = SELECT فقط
--
-- (b) الدالتان:
-- select proname, pg_get_function_identity_arguments(oid) as args,
--        prosecdef, proconfig
--   from pg_proc
--  where oid in ('public.update_provider_order_location(uuid,double precision,double precision,double precision)'::regprocedure,
--                'public.clear_order_provider_location()'::regprocedure);
-- -- expect: prosecdef = true، proconfig = {search_path=}
--
-- (c) النشر في Realtime ومهمة cron:
-- select * from pg_publication_tables
--  where pubname = 'supabase_realtime' and tablename = 'order_provider_locations';
-- select jobname, schedule, active from cron.job
--  where jobname = 'purge-order-provider-locations';
--
-- (d) provider_complete_order يحمل الشرطين:
-- select prosrc like '%PROVIDER_LOCATION_STALE%' as provider_guard,
--        prosrc like '%OWNER_LOCATION_STALE%' as owner_guard
--   from pg_proc where oid = 'public.provider_complete_order(uuid)'::regprocedure;
-- -- expect: true, true
