-- =============================================================================
-- إصلاحات برج المراقبة — 2026-11-30
--
-- لم تُطبَّق بعد — يُنفَّذ الملف مرة واحدة من SQL Editor في لوحة Supabase،
-- ثم يُنقل إلى supabase/migrations/<النسخة_الحقيقية>_admin_dashboard_repairs.sql
-- ويُسجَّل في supabase/migrations_live.json (نفس نمط client_events.sql).
--
-- داخله ٤ دوال:
--   1) admin_ban_history        — يرمي 42804 (structure of query does not
--      match function result type): النسخة الحيّة على الخادم تختلف عن
--      الريبو، ونوع عمود راجع لا يطابق توقيع RETURNS TABLE. الحل: DROP +
--      CREATE بنسخة محصّنة فيها cast صريح على كل عمود، وتخرج action جاهزة
--      للعرض «ban»/«unban» حتى لا تحتاج اللوحة أي تعديل.
--      وكل الدوال القديمة تحوّلت إلى DROP + CREATE، لأن create or replace
--      يرفض تغيير توقيع الإرجاع لو كانت نسخة الخادم مختلفة.
--   2) admin_list_frozen_accounts — كان يرمي 42703 (column pr.address does not
--      exist): العنوان على providers لا profiles. صار يقرأ
--      coalesce(workplace_address, address) كما تفعل بقية دوال الخريطة.
--   3) admin_list_rating_reviews — كان يرمي 42804 (structure of query does
--      not match function result type): على PostgreSQL 14+ يُرجع extract()
--      نوع numeric بينما الدالة تعلن double precision. صار هناك cast صريح،
--      ونُظّفت صياغة lateral (أُزيلت البادئة غير اللازمة) بنفس المخرجات.
--   4) admin_order_detail (جديدة) — تفاصيل الطلب التي كانت مفقودة من اللوحة:
--      معرّفات الطرفين (لإرسال رسالة للشخص الصحيح بلا بحث بالاسم)، الهاتف،
--      السجل الزمني الكامل من order_events، مراجعة السعر بعد الكشف، التقييم،
--      وروابط المرفقات. القراءة بحارس assert_admin (aal2) مثل كل admin_*.
--
-- ملاحظة خصوصية: هنا اللوحة الإدارية فقط — باقي تطبيق المستخدمين لا يتغيّر
-- شيء في تعريض أرقام الهواتف. سر الطلب (owner phone flow) كما هو.
-- =============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1) admin_ban_history — إعادة بناء كاملة (DROP + CREATE)
--    كل عمود راجع عليه cast صريح حتى لا يتكرر 42804 مهما كان تعريف
--    الأعمدة على الخادم، و action تخرج «ban»/«unban» جاهزة للعرض.
-- ---------------------------------------------------------------------------
drop function if exists public.admin_ban_history(int, int);

create function public.admin_ban_history(
  p_page      int  default 1,
  p_page_size int  default 25
)
returns table (
  action           text,
  created_at       timestamptz,
  target_id        uuid,
  target_name      text,
  target_email     text,
  reason           text,
  ban_days         int,
  banned_until     timestamptz,
  currently_banned boolean,
  total_count      bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page int := greatest(coalesce(p_page, 1), 1);
  v_size int := least(greatest(coalesce(p_page_size, 25), 1), 100);
begin
  perform public.assert_admin();

  return query
  with base as (
    select
      case when x.action = 'ban_user' then 'ban'::text else 'unban'::text end
                                                                      as act,
      x.created_at::timestamptz                                       as created_at,
      x.target_user_id::uuid                                          as tid,
      (x.details->>'reason')::text                                    as r,
      nullif(x.details->>'ban_days', '')::int                         as bd,
      nullif(x.details->>'banned_until', '')::timestamptz             as bu,
      coalesce(tp.full_name, ta.email)::text                          as t_name,
      ta.email::text                                                  as t_email,
      exists (
        select 1 from auth.users du
        where du.id = x.target_user_id
          and du.banned_until is not null
          and du.banned_until > now()
      )::boolean                                                      as cb,
      (count(*) over ())::bigint                                      as total
    from (
      select x.*, row_number() over (order by x.created_at desc) as rn
      from public.admin_audit_log x
      where x.action in ('ban_user', 'unban_user')
    ) x
    left join public.profiles tp on tp.id = x.target_user_id
    left join auth.users    ta   on ta.id = x.target_user_id
  )
  select
    b.act, b.created_at, b.tid, b.t_name, b.t_email,
    b.r, b.bd, b.bu, b.cb, b.total
  from base b
  order by b.created_at desc
  limit v_size offset (v_page - 1) * v_size;
end;
$$;

revoke all on function public.admin_ban_history(int, int) from public, anon, authenticated;
grant execute on function public.admin_ban_history(int, int) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2) admin_list_frozen_accounts — العنوان من providers لا profiles
-- ---------------------------------------------------------------------------
drop function if exists public.admin_list_frozen_accounts(int, int, text);

create function public.admin_list_frozen_accounts(
  p_page      int default 1,
  p_page_size int default 25,
  p_search    text default null
)
returns table (
  user_id       uuid,
  full_name     text,
  phone_number  text,
  role          text,
  workshop_name text,
  address       text,
  frozen_at     timestamptz,
  reason_code   text,
  reason_text   text,
  total_count   bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page   int := greatest(coalesce(p_page, 1), 1);
  v_size   int := least(greatest(coalesce(p_page_size, 25), 1), 100);
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
begin
  perform public.assert_admin();

  return query
  select pr.id,
         coalesce(nullif(btrim(pr.full_name), ''), '') as full_name,
         pr.phone_number,
         pr.role::text,
         pv.workshop_name,
         coalesce(nullif(btrim(pv.workplace_address), ''), pv.address) as address,
         pr.frozen_at,
         pr.frozen_reason_code,
         pr.frozen_reason_text,
         count(*) over () as total_count
    from public.profiles pr
    left join public.providers pv on pv.id = pr.id
   where pr.frozen_at is not null
     and (
       v_search is null
       or pr.full_name ilike '%' || v_search || '%'
       or pr.phone_number ilike '%' || v_search || '%'
     )
   order by pr.frozen_at desc
   offset (v_page - 1) * v_size
   limit v_size;
end;
$$;

revoke all on function public.admin_list_frozen_accounts(int, int, text)
  from public, anon, authenticated;
grant execute on function public.admin_list_frozen_accounts(int, int, text)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3) admin_list_rating_reviews — إصلاح صياغة lateral (42804)
--    نفس الأعمدة المرجعة تمامًا حتى لا يتغيّر العميل.
-- ---------------------------------------------------------------------------
drop function if exists public.admin_list_rating_reviews(text, integer, integer);

create function public.admin_list_rating_reviews(
  p_status text default 'pending',
  p_page integer default 1,
  p_page_size integer default 20
)
returns table (
  rating_id uuid,
  order_id uuid,
  provider_id uuid,
  provider_name text,
  owner_id uuid,
  owner_name text,
  rating integer,
  comment text,
  review_status text,
  review_reasons jsonb,
  order_duration_seconds double precision,
  tracking_points integer,
  moved_meters double precision,
  service_type_id text,
  service_name_ar text,
  rating_created_at timestamptz,
  total_count bigint
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_status text := lower(btrim(coalesce(p_status, 'pending')));
  v_page int := greatest(coalesce(p_page, 1), 1);
  v_size int := least(greatest(coalesce(p_page_size, 20), 1), 50);
begin
  perform public.assert_admin();

  if v_status not in ('pending', 'approved', 'rejected', 'all') then
    raise exception 'INVALID_RATING_DECISION';
  end if;

  return query
  select
    r.id,
    r.order_id,
    r.provider_id,
    coalesce(nullif(btrim(pr.workshop_name), ''), pp.full_name) as provider_name,
    r.user_id,
    pf.full_name as owner_name,
    r.rating,
    r.comment,
    r.review_status::text,
    r.review_reasons,
    extract(epoch from (o.updated_at - o.created_at))::double precision as order_duration_seconds,
    coalesce((select count(*)::int
                from public.order_provider_location_points p
               where p.order_id = r.order_id and p.provider_id = r.provider_id), 0) as tracking_points,
    coalesce((
      select public.earth_distance(
               public.ll_to_earth(first_p.latitude, first_p.longitude),
               public.ll_to_earth(last_p.latitude, last_p.longitude))
      from (select p.latitude, p.longitude
              from public.order_provider_location_points p
             where p.order_id = r.order_id and p.provider_id = r.provider_id
             order by p.recorded_at asc, p.id asc limit 1) first_p
      cross join (select p.latitude, p.longitude
                    from public.order_provider_location_points p
                   where p.order_id = r.order_id and p.provider_id = r.provider_id
                   order by p.recorded_at desc, p.id desc limit 1) last_p
    ), 0) as moved_meters,
    o.service_type_id,
    st.name_ar,
    r.created_at,
    count(*) over () as total_count
  from public.ratings r
  join public.orders o on o.id = r.order_id
  join public.profiles pf on pf.id = r.user_id
  join public.profiles pp on pp.id = r.provider_id
  left join public.providers pr on pr.id = r.provider_id
  left join public.service_types st on st.id = o.service_type_id
  where (v_status = 'all' or r.review_status::text = v_status)
  order by r.created_at desc, r.id desc
  limit v_size offset ((v_page - 1) * v_size);
end;
$function$;

revoke all on function public.admin_list_rating_reviews(text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.admin_list_rating_reviews(text, integer, integer)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4) admin_order_detail — تفاصيل الطلب الكاملة للوحة
--    القراءة فقط. لا تعديل بيانات ولا تعريض جديد لتطبيق المستخدمين.
-- ---------------------------------------------------------------------------
drop function if exists public.admin_order_detail(uuid);

create function public.admin_order_detail(p_order_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_result jsonb;
begin
  perform public.assert_admin();

  select jsonb_build_object(
    'order', jsonb_build_object(
      'id',                      o.id,
      'status',                  o.status::text,
      'service',                 st.name_ar,
      'offered_price',           o.offered_price,
      'currency',                o.currency,
      'car_make',                o.car_make,
      'car_model',               o.car_model,
      'car_year',                o.car_year,
      'car_title',               nullif(trim(concat(o.car_make, ' ', o.car_model, ' ', coalesce(o.car_year::text, ''))), ''),
      'address_text',            o.address_text,
      'notes',                   o.notes,
      'provider_notes',          o.provider_notes,
      'eta_minutes',             o.eta_minutes,
      'share_phone',             o.share_phone,
      'auto_cancel',             o.auto_cancel,
      'respond_deadline',        o.respond_deadline,
      'dispatch_mode',           o.dispatch_mode,
      'pricing_mode',            o.pricing_mode,
      'created_at',              o.created_at,
      'updated_at',              o.updated_at,
      'completion_requested_at', o.completion_requested_at,
      'completion_confirmed_at', o.completion_confirmed_at,
      'attachments',             coalesce(to_jsonb(o.attachments), '[]'::jsonb),
      'provider_attachments',    coalesce(to_jsonb(o.provider_attachments), '[]'::jsonb)
    ),
    'owner', jsonb_build_object(
      'id',    o.car_owner_id,
      'name',  coalesce(nullif(btrim(op.full_name), ''), oa.email),
      'phone', coalesce(op.phone_number, o.owner_phone),
      'role',  op.role::text
    ),
    'provider', case
      when o.provider_id is null then null
      else jsonb_build_object(
        'id',            o.provider_id,
        'name',          coalesce(nullif(btrim(pp.full_name), ''), pa.email),
        'phone',         pp.phone_number,
        'workshop_name', pv.workshop_name
      )
    end,
    'unit', case
      when pu.id is null then null
      else jsonb_build_object(
        'id',           pu.id,
        'label',        pu.label,
        'make',         pu.make,
        'model',        pu.model,
        'year',         pu.year,
        'plate_number', pu.plate_number,
        'status',       pu.status
      )
    end,
    'events', coalesce((
      select jsonb_agg(jsonb_build_object(
               'event',      e.event,
               'actor_id',   e.actor_id,
               'actor_name', ap.full_name,
               'created_at', e.created_at
             ) order by e.created_at)
        from public.order_events e
        left join public.profiles ap on ap.id = e.actor_id
       where e.order_id = o.id
    ), '[]'::jsonb),
    'price_revision', (
      select jsonb_build_object(
               'old_price',       rv.old_price,
               'new_price',       rv.new_price,
               'reason',          rv.reason,
               'status',          rv.status,
               'provider_choice', rv.provider_choice,
               'decided_at',      rv.decided_at,
               'created_at',      rv.created_at,
               'attachments',     coalesce(to_jsonb(rv.attachments), '[]'::jsonb)
             )
        from public.order_price_revisions rv
       where rv.order_id = o.id
    ),
    'rating', (
      select jsonb_build_object(
               'rating',        rt.rating,
               'comment',       rt.comment,
               'review_status', rt.review_status::text,
               'created_at',    rt.created_at
             )
        from public.ratings rt
       where rt.order_id = o.id
    )
  )
  into v_result
  from public.orders o
  left join public.service_types st on st.id = o.service_type_id
  left join public.profiles  op on op.id = o.car_owner_id
  left join auth.users       oa on oa.id = o.car_owner_id
  left join public.profiles  pp on pp.id = o.provider_id
  left join auth.users       pa on pa.id = o.provider_id
  left join public.providers pv on pv.id = o.provider_id
  left join public.provider_units pu on pu.id = o.unit_id
  where o.id = p_order_id;

  if v_result is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  return v_result;
end;
$$;

revoke all on function public.admin_order_detail(uuid) from public, anon, authenticated;
grant execute on function public.admin_order_detail(uuid) to authenticated, service_role;

commit;

-- =============================================================================
-- تحقّق بعد التطبيق (شغّل هذا وحده، النتيجة المتوقعة 4 صفوف):
--
--   select p.proname,
--          pg_get_function_identity_arguments(p.oid) as args,
--          pg_get_function_result(p.oid)             as result
--     from pg_proc p
--     join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public'
--      and p.proname in ('admin_ban_history','admin_list_frozen_accounts',
--                        'admin_list_rating_reviews','admin_order_detail')
--    order by p.proname;
--
-- توقَّع في عمود result أن admin_ban_history ينتهي بـ
--   total_count bigint
-- (لو ظهر غير ذلك، فالإصدار القديم ما زال نافذًا — أعد تنفيذ الملف كاملًا.)
--
-- (لا يمكن استدعاء الدوال نفسها من SQL Editor لأن assert_admin يشترط جلسة
--  admin بـ aal2 — الاختبار الحقيقي فتح التبويبات في اللوحة بعد التطبيق.)
-- =============================================================================
