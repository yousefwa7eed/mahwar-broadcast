-- ============================================================================
-- SOS لكل خدمات الطوارئ — توسيع التوزيع من «ونش فقط» إلى «الخدمة المطلوبة»
--
-- يُطبَّق يدوياً في SQL Editor على المشروع الحي، ثم يُسجَّل بعدها في
-- supabase_migrations.schema_migrations و supabase/migrations_live.json
-- والملف داخل supabase/migrations/ باسم يطابق وقت التطبيق الفعلي.
--
-- applied as: 20261130114500 (hand-applied by the owner in the SQL Editor
-- ~11:45 Cairo 2026-11-30; registered the same day).
--
-- قرار منتج (2026-11-30): كل حالات النجدة طوارئ — العجلة تُوزَّع على مزوّد
-- إطارات، البطارية على مزوّد بطاريات، عطل الموتور على ميكانيكي الطوارئ؛
-- والحادث/«أخرى»/غياب الاختيار يذهبون للونش كاحتياط شامل ينقل السيارة
-- لأقرب ورشة. نفس نافذتين × دقيقتين ونفس قناة الإنذار لكل الخدمات.
--
-- نموذج التهديد:
--   * p_service_type_id نص يأتي من عميل مُصادَق ولا يُوثَق به؛ أي قيمة غير
--     موجودة في service_types تنهار إلى 'crane' (السلوك القديم) بدل رفض
--     الطارئ أو توجيهه لخدمة وهمية.
--   * التوقيعات القديمة (عدد وسيطات أقل) تُحذف صراحة في نهاية الملف حتى لا
--     يبقى مدخلاً قديماً يتجاوز اختيار الخدمة.
--   * fallback (أرقام الاتصال الأخيرة) يفضّل مزوّدي الخدمة المطلوبة ثم
--     الأوناش، بشرط الجاهزية الحرفي نفسه (وحدة نشطة + سائق + لا on_site)
--     من 20261124140210 — لا توسيع لتعرّض بيانات المزوّد.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 0) محلّل الخدمة المشترك — يُسقط أي معرّف غير معروف إلى الونش.
--    داخلية تماماً: لا تناديها إلا دوال SECURITY DEFINER الأخرى.
-- ---------------------------------------------------------------------------
create or replace function public._sos_resolve_service(p_service_type_id text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when v_req is not null
     and exists (select 1 from public.service_types st where st.id = v_req)
    then v_req
    else 'crane'
  end
  from (select nullif(btrim(coalesce(p_service_type_id, '')), '') as v_req) s;
$$;

revoke all on function public._sos_resolve_service(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 1) sos_preview — يستقبل p_service_type_id الاختياري ويوزّع عليه.
--    بقية المنطق كما هو حرفياً (التحقق من الجلسة/الموقع/طلب نشط، وبناء
--    المزوّد، ونافذة 120 ثانية ومحاولتان).
-- ---------------------------------------------------------------------------
create or replace function public.sos_preview(
  p_latitude double precision,
  p_longitude double precision,
  p_service_type_id text default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_service  text := public._sos_resolve_service(p_service_type_id);
  v_pick     record;
  v_provider jsonb;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if p_latitude is null or p_latitude < -90 or p_latitude > 90 then
    raise exception 'INVALID_LATITUDE';
  end if;
  if p_longitude is null or p_longitude < -180 or p_longitude > 180 then
    raise exception 'INVALID_LONGITUDE';
  end if;

  if exists (
    select 1 from public.orders o
     where o.car_owner_id = v_uid
       and o.status in ('pending'::public.order_status,
                        'priced'::public.order_status,
                        'confirmed'::public.order_status)
  ) then
    raise exception 'ACTIVE_ORDER_EXISTS';
  end if;

  select * into v_pick
  from public._sos_pick_provider(p_latitude, p_longitude, v_service, '{}'::uuid[])
  limit 1;

  if v_pick.provider_id is null then
    return jsonb_build_object(
      'provider', null,
      'fallback', coalesce((
        select jsonb_agg(jsonb_build_object(
                 'full_name', f.full_name,
                 'workshop_name', f.workshop_name,
                 'phone_number', f.phone_number,
                 'distance_meters', f.distance_meters
               ) order by f.distance_meters)
        from public.sos_fallback_providers(p_latitude, p_longitude, v_service) f
      ), '[]'::jsonb),
      'window_seconds', 120,
      'attempts_max', 2
    );
  end if;

  select jsonb_build_object(
           'id', pp.provider_id,
           'full_name', pp.full_name,
           'workshop_name', pp.workshop_name,
           'avatar_id', pp.avatar_id,
           'avatar_url', pp.avatar_url,
           'avg_rating', round(coalesce(pp.avg_rating, 0)::numeric, 1),
           'rating_count', pp.rating_count,
           'distance_meters', v_pick.distance_meters,
           'eta_minutes', greatest(
             4, ceil(v_pick.distance_meters / 450.0::double precision)::integer
           ),
           'completed_orders', (
             select count(*) from public.orders o
              where o.provider_id = pp.provider_id
                and o.status = 'completed'::public.order_status
           )
         )
    into v_provider
    from public.public_provider_profiles pp
   where pp.provider_id = v_pick.provider_id;

  return jsonb_build_object(
    'provider', v_provider,
    'fallback', '[]'::jsonb,
    'window_seconds', 120,
    'attempts_max', 2
  );
end;
$$;

revoke all on function public.sos_preview(double precision, double precision, text)
  from public, anon;
grant execute on function public.sos_preview(double precision, double precision, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 2) request_sos — p_service_type_id الاختياري؛ الخادم يحسم الخدمة ولا يثق
--    بمعرّف العميل إلا بعد التحقق من service_types (عبر _sos_resolve_service).
--    بقية المنطق كما هو حرفياً: قفل سقف الطلبين، لقطة السيارة، النافذة،
--    الإشعار باسم الخدمة الحقيقي (يصل نصاً للـ push عبر notification_text.ts).
-- ---------------------------------------------------------------------------
create or replace function public.request_sos(
  p_latitude double precision,
  p_longitude double precision,
  p_problem text default null,
  p_address_text text default null,
  p_vehicle_id uuid default null,
  p_service_type_id text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_owner       uuid := auth.uid();
  v_role        public.user_role;
  v_vehicle     uuid;
  v_brand_id    text;
  v_brand_name  text;
  v_model_name  text;
  v_trim_id     text;
  v_trim_name   text;
  v_color_id    text;
  v_color_name  text;
  v_year        integer;
  v_plate       text;
  v_service     text := public._sos_resolve_service(p_service_type_id);
  v_service_nm  text;
  v_problem     text := nullif(btrim(coalesce(p_problem, '')), '');
  v_pick        record;
  v_expires     timestamptz;
  v_id          uuid;
begin
  if v_owner is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select p.role into v_role from public.profiles p where p.id = v_owner;
  if v_role is distinct from 'car_owner'::public.user_role then
    raise exception 'NOT_OWNER';
  end if;

  if not public.get_my_phone_verified() then
    raise exception 'PHONE_NOT_VERIFIED';
  end if;

  if p_latitude is null or p_latitude < -90 or p_latitude > 90 then
    raise exception 'INVALID_LATITUDE';
  end if;
  if p_longitude is null or p_longitude < -180 or p_longitude > 180 then
    raise exception 'INVALID_LONGITUDE';
  end if;

  -- سقف طلبين نشطين (يشمل النجدة)، بنفس القفل الذرّي المستخدم في
  -- create_order_for_provider حتى لا يتجاوزهما طلبان متزامنان.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('owner_active_orders:' || v_owner::text, 0)
  );
  if (
    select count(*) from public.orders o
     where o.car_owner_id = v_owner
       and o.status in ('pending'::public.order_status,
                        'priced'::public.order_status,
                        'confirmed'::public.order_status)
  ) >= 2 then
    raise exception 'ACTIVE_ORDER_LIMIT';
  end if;

  select st.name_ar into v_service_nm
  from public.service_types st
  where st.id = v_service;

  if v_service_nm is null then
    raise exception 'SERVICE_UNAVAILABLE';
  end if;

  v_vehicle := p_vehicle_id;
  if v_vehicle is null then
    select v.id into v_vehicle
    from public.vehicles v
    where v.user_id = v_owner
    order by v.is_default desc, v.created_at asc
    limit 1;
  end if;
  if v_vehicle is null then
    raise exception 'VEHICLE_NOT_FOUND';
  end if;

  select b.id, b.name_ar, m.name_ar, t.id, t.name_ar,
         v.color_id, c.name_ar, v.model_year,
         nullif(concat_ws(' ', v.plate_letters, v.plate_digits), '')
    into v_brand_id, v_brand_name, v_model_name, v_trim_id, v_trim_name,
         v_color_id, v_color_name, v_year, v_plate
  from public.vehicles v
  join public.vehicle_trims t on t.id = v.trim_id
  join public.vehicle_generations g on g.id = t.generation_id
  join public.vehicle_models m on m.id = g.model_id
  join public.vehicle_brands b on b.id = m.brand_id
  left join public.vehicle_colors c on c.id = v.color_id
  where v.id = v_vehicle and v.user_id = v_owner;

  if not found then
    raise exception 'VEHICLE_NOT_FOUND';
  end if;

  select * into v_pick
  from public._sos_pick_provider(p_latitude, p_longitude, v_service, '{}'::uuid[])
  limit 1;

  if v_pick.provider_id is null then
    raise exception 'SOS_NO_PROVIDERS';
  end if;

  v_expires := now() + interval '120 seconds';

  insert into public.orders (
    car_owner_id, provider_id, service_type_id, status,
    car_make, car_model, car_year,
    vehicle_id, car_brand_id, car_trim_id, car_trim,
    car_color_id, car_color, car_plate,
    latitude, longitude, address_text, notes,
    owner_phone, currency, auto_cancel, share_phone, attachments,
    is_sos, sos_consent_at
  ) values (
    v_owner, v_pick.provider_id, v_service, 'pending',
    v_brand_name, v_model_name, v_year,
    v_vehicle, v_brand_id, v_trim_id, v_trim_name,
    v_color_id, v_color_name, v_plate,
    p_latitude, p_longitude,
    nullif(btrim(coalesce(p_address_text, '')), ''), v_problem,
    null, 'EGP', true, false, null,
    true, now()
  )
  returning id into v_id;

  update public.orders
     set respond_deadline = v_expires
   where id = v_id;

  insert into public.sos_dispatches (
    order_id, attempt, provider_id, score, score_breakdown, expires_at
  ) values (
    v_id, 1, v_pick.provider_id, v_pick.score, v_pick.breakdown, v_expires
  );

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_pick.provider_id,
    v_id,
    'sos_request',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', v_service_nm,
      'problem', v_problem,
      'distance_meters', v_pick.distance_meters,
      'expires_at', v_expires,
      'attempt', 1
    )
  );

  return public.sos_status(v_id);
end;
$function$;

revoke all on function public.request_sos(double precision, double precision, text, text, uuid, text)
  from public, anon;
grant execute on function public.request_sos(double precision, double precision, text, text, uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 3) sos_fallback_providers — يفضّل مزوّدي الخدمة المطلوبة ثم الأوناش.
--    شرط الجاهزية الحرفي من 20261124140210 (وحدة نشطة + سائق + لا on_site)
--    لا يتغير؛ يتغير فقط ترشيح «من يُعرض كرقم أخير».
-- ---------------------------------------------------------------------------
create or replace function public.sos_fallback_providers(
  p_latitude double precision,
  p_longitude double precision,
  p_service_type_id text default null
)
returns table (
  full_name text,
  workshop_name text,
  phone_number text,
  distance_meters double precision
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    v.full_name,
    v.workshop_name,
    v.phone_number,
    round(
      public.earth_distance(
        public.ll_to_earth(p_latitude, p_longitude),
        public.ll_to_earth(v.latitude, v.longitude)
      )::numeric,
      0
    )::double precision as distance_meters
  from public.public_provider_profiles v
  join public.providers pr on pr.id = v.provider_id
  cross join (select public._sos_resolve_service(p_service_type_id) as svc) s
  where (v.services @> array[s.svc] or (s.svc <> 'crane' and v.services @> array['crane']))
    and v.support_scope <> 'on_site'
    -- الفردي لا يُعرض كنجدة قبل إقرار وضعه.
    and (pr.org_type = 'company' or pr.work_mode is not null)
    and v.phone_number is not null
    and public.earth_distance(
          public.ll_to_earth(p_latitude, p_longitude),
          public.ll_to_earth(v.latitude, v.longitude)
        ) <= 50000
    and exists (
      select 1
        from public.provider_units u
       where u.provider_id = v.provider_id
         and u.status = 'active'
         and u.driver_id is not null
         and (pr.org_type <> 'company' or (u.make is not null and u.model is not null))
         and exists (
           select 1 from public.provider_unit_specializations us
            where us.unit_id = u.id
              and us.service_type_id in (s.svc, 'crane')
         )
    )
  order by (v.services @> array[s.svc]) desc, distance_meters asc
  limit 5;
$$;

revoke all on function public.sos_fallback_providers(double precision, double precision, text)
  from public, anon;
grant execute on function public.sos_fallback_providers(double precision, double precision, text)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 4) sos_status — fallback يُحسب بخدمة الطلب الفعلية لا بالونش دائماً.
--    بقية الجسم كما هو حرفياً.
-- ---------------------------------------------------------------------------
create or replace function public.sos_status(p_order_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := auth.uid();
  v_order     public.orders;
  v_attempt   smallint;
  v_outcome   text;
  v_expires   timestamptz;
  v_provider  jsonb;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_order
  from public.orders
  where id = p_order_id;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.car_owner_id is distinct from v_uid
     and v_order.provider_id is distinct from v_uid then
    raise exception 'ORDER_NOT_FOUND_OR_FORBIDDEN';
  end if;
  if not v_order.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;

  select sd.attempt, sd.outcome, sd.expires_at
    into v_attempt, v_outcome, v_expires
    from public.sos_dispatches sd
   where sd.order_id = p_order_id
   order by sd.attempt desc
   limit 1;

  if v_order.provider_id is not null then
    select jsonb_build_object(
             'id', pp.provider_id,
             'full_name', pp.full_name,
             'workshop_name', pp.workshop_name,
             'avatar_id', pp.avatar_id,
             'avatar_url', pp.avatar_url,
             'avg_rating', round(coalesce(pp.avg_rating, 0)::numeric, 1),
             'rating_count', pp.rating_count,
             'phone_number',
               case when v_order.status = 'confirmed' then pp.phone_number else null end,
             'distance_meters', round(
               public.earth_distance(
                 public.ll_to_earth(v_order.latitude, v_order.longitude),
                 public.ll_to_earth(pp.latitude, pp.longitude)
               )::numeric, 0),
             'eta_minutes', v_order.eta_minutes,
             'completed_orders', (
               select count(*) from public.orders o
                where o.provider_id = pp.provider_id
                  and o.status = 'completed'::public.order_status
             )
           )
      into v_provider
      from public.public_provider_profiles pp
     where pp.provider_id = v_order.provider_id;
  end if;

  return jsonb_build_object(
    'order', to_jsonb(v_order),
    'dispatch', case when v_attempt is null then null else jsonb_build_object(
      'attempt', v_attempt,
      'attempts_max', 2,
      'outcome', v_outcome,
      'expires_at', v_expires,
      'window_seconds', 120,
      'seconds_left', greatest(
        0, extract(epoch from (v_expires - now()))::integer
      )
    ) end,
    'provider', v_provider,
    'fallback', case
      when v_order.status in ('cancelled'::public.order_status,
                              'rejected_by_provider'::public.order_status,
                              'rejected_by_owner'::public.order_status)
      then coalesce((
        select jsonb_agg(jsonb_build_object(
                 'full_name', f.full_name,
                 'workshop_name', f.workshop_name,
                 'phone_number', f.phone_number,
                 'distance_meters', f.distance_meters
               ) order by f.distance_meters)
        from public.sos_fallback_providers(
               v_order.latitude, v_order.longitude, v_order.service_type_id
             ) f
      ), '[]'::jsonb)
      else '[]'::jsonb
    end
  );
end;
$$;

revoke all on function public.sos_status(uuid) from public, anon;
grant execute on function public.sos_status(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 5) حذف التوقيعات القديمة — بلا cascade: لا تعتمد عليها أي دالة أخرى
--    (الكرون والعميل ينادون بالأسماء، وPostgREST يطابق عدد الوسيطات).
-- ---------------------------------------------------------------------------
drop function public.sos_preview(double precision, double precision);
drop function public.request_sos(double precision, double precision, text, text, uuid);
drop function public.sos_fallback_providers(double precision, double precision);

-- ---------------------------------------------------------------------------
-- تحقق سريع بعد التطبيق (يُشغَّل منفصلاً):
--   select public._sos_resolve_service('tire');      -- tire
--   select public._sos_resolve_service('bogus');     -- crane
--   select public._sos_resolve_service(null);        -- crane
--   select proname, oidvectortypes(proargtypes) from pg_proc
--    where proname in ('sos_preview','request_sos','sos_fallback_providers')
--    order by proname;                                -- 3 وسيطات لكل منها فقط
-- ---------------------------------------------------------------------------
