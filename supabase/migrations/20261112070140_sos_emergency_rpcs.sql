-- =============================================================================
-- SOS (نجدة فورية / ونش) — دوال التوزيع والاختيار
-- =============================================================================
-- يعتمد على sos_emergency_schema.sql (is_sos / sos_consent_at / sos_dispatches).
--
-- المسار الكامل:
--   sos_preview()          → يعرض للعميل المزوّد الذي سيُرسل إليه الطلب (بلا إنشاء)
--   request_sos()          → موافقة العميل النهائية: إنشاء الطلب + العرض الأول
--   sos_accept()           → قبول المزوّد + ETA → status='confirmed' (يفتح الرقم)
--   sos_decline()          → رفض المزوّد → توزيع فوري على المزوّد التالي
--   sos_cancel()           → إلغاء العميل قبل القبول
--   sos_provider_withdraw()→ انسحاب المزوّد بعد القبول (تنبيه العميل)
--   sos_status()           → مصدر الحالة الوحيد لشاشتي العميل والمزوّد
--   sos_fallback_providers()→ أرقام أوناش مسجّلة في التطبيق كخيار أخير
--   sos_cascade()          → pg_cron كل 10 ثوانٍ: انتهاء النوافذ والتوزيع التالي
--
-- الاختيار (5 عوامل، الأوزان داخل _sos_pick_provider):
--   المسافة 40% / التقييم 22% / النشاط 13% / حداثة الموقع 15% / الموثوقية 10%
--   * التقييم مرجّح بنيّة مسبقة 4.0 بخمسة أصوات: مزوّد جديد بلا تقييمات لا
--     يُحرم، ولا يتصدر مزوّد بتقييم واحد.
--   * النشاط = عدد الطلبات المكتملة في آخر 90 يوماً (حجم العمل الفعلي).
--   * حداثة الموقع من providers.location_updated_at (نبضة الموقع) — تفصل بين
--     مزوّد يعمل الآن ومزوّد آخر ظهور له قديم.
--   * الموثوقية من سجل عروض النجدة السابقة (قبول مقابل رفض/انتهاء) بنيّة 0.8.
--   جميع العوامل محسوبة على الخادم؛ العميل لا يرسل أي ترتيب أو مزوّد مقترح.
--
-- النوافذ: محاولتان × 120 ثانية. عند نفاد المحاولتين يُلغى الطلب ويُنبَّه
-- العميل (sos_failed) مع قائمة أرقام الأوناش المسجّلة (sos_fallback_providers).
--
-- طُبِّق على المشروع الحي كـ 20261112070140 (انظر اسم الملف والالتزام).
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 1) _sos_pick_provider — الترتيب الذكي (داخلي)
--    * يستثني المزوّدين المستبعدين (عُرض عليهم الطلب سابقاً في نفس النجدة).
--    * يستثني المزوّد المشغول (confirmed على طلب آخر) — نفس قاعدة الفهرس
--      orders_single_confirmed_per_provider، لكن مبكراً حتى لا نعرض عليه
--      عرضاً سيفشل عند القبول.
--    * is_provider_eligible_for_order يشترط online + التخصص + نطاق 50 كم +
--      نافذة السماح بعد الخروج (ساعتان) — لا نكرر هذه الشروط هنا.
-- -----------------------------------------------------------------------------
create or replace function public._sos_pick_provider(
  p_latitude double precision,
  p_longitude double precision,
  p_service_type_id text,
  p_excluded uuid[] default '{}'::uuid[]
)
returns table (
  provider_id uuid,
  score double precision,
  distance_meters double precision,
  breakdown jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
  with candidates as (
    select
      v.provider_id,
      public.earth_distance(
        public.ll_to_earth(p_latitude, p_longitude),
        public.ll_to_earth(v.latitude, v.longitude)
      ) as dist_m,
      coalesce(v.avg_rating, 0)::double precision as avg_rating,
      coalesce(v.rating_count, 0)::double precision as rating_count,
      (select count(*)
         from public.orders o
        where o.provider_id = v.provider_id
          and o.status = 'completed'::public.order_status
          and o.updated_at > now() - interval '90 days') as completed_90d,
      (select pr.location_updated_at
         from public.providers pr
        where pr.id = v.provider_id) as loc_updated_at,
      (select count(*)
         from public.sos_dispatches sd
        where sd.provider_id = v.provider_id
          and sd.outcome = 'accepted') as sos_accepted,
      (select count(*)
         from public.sos_dispatches sd
        where sd.provider_id = v.provider_id
          and sd.outcome in ('declined', 'expired', 'failed')) as sos_missed
    from public.public_provider_profiles v
    where public.is_provider_eligible_for_order(
            v.provider_id, p_service_type_id, p_latitude, p_longitude, 50000
          )
      and not (v.provider_id = any (coalesce(p_excluded, '{}'::uuid[])))
      and not exists (
        select 1
          from public.orders o
         where o.provider_id = v.provider_id
           and o.status = 'confirmed'::public.order_status
      )
  ),
  scored as (
    select
      c.*,
      greatest(
        0::double precision,
        1::double precision - (c.dist_m / 25000.0::double precision)
      ) as s_distance,
      ((c.rating_count * c.avg_rating) + (5::double precision * 4.0::double precision))
        / ((c.rating_count + 5::double precision) * 5.0::double precision) as s_rating,
      least(1.0::double precision, c.completed_90d / 100.0::double precision) as s_activity,
      case
        when c.loc_updated_at is null then 0.2::double precision
        else greatest(
               0.2::double precision,
               1::double precision - (
                 extract(epoch from (now() - c.loc_updated_at)) / 14400.0::double precision
               )
             )
      end as s_freshness,
      ((c.sos_accepted + 0.8::double precision * 4)
        / (c.sos_accepted + c.sos_missed + 4::double precision)) as s_reliability
    from candidates c
  )
  select
    s.provider_id,
    round(
      (0.40::double precision * s.s_distance
       + 0.22::double precision * s.s_rating
       + 0.13::double precision * s.s_activity
       + 0.15::double precision * s.s_freshness
       + 0.10::double precision * s.s_reliability)::numeric,
      4
    )::double precision as score,
    round(s.dist_m::numeric, 1)::double precision as distance_meters,
    jsonb_build_object(
      'distance', round(s.s_distance::numeric, 3),
      'rating', round(s.s_rating::numeric, 3),
      'activity', round(s.s_activity::numeric, 3),
      'freshness', round(s.s_freshness::numeric, 3),
      'reliability', round(s.s_reliability::numeric, 3),
      'distance_meters', round(s.dist_m::numeric, 0),
      'avg_rating', round(s.avg_rating::numeric, 2),
      'rating_count', s.rating_count,
      'completed_90d', s.completed_90d,
      'sos_accepted', s.sos_accepted,
      'sos_missed', s.sos_missed,
      'location_updated_at', s.loc_updated_at
    ) as breakdown
  from scored s
  order by score desc, s.dist_m asc
  limit 5;
$$;

comment on function public._sos_pick_provider(double precision, double precision, text, uuid[]) is
  'Internal SOS ranking: distance 40% / weighted rating 22% / 90-day activity 13% / location freshness 15% / prior SOS reliability 10%. Excludes busy and already-offered providers.';

revoke all on function public._sos_pick_provider(double precision, double precision, text, uuid[])
  from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 2) _sos_fail — إنهاء نجدة بلا مزوّد + تنبيه العميل
-- -----------------------------------------------------------------------------
create or replace function public._sos_fail(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner   uuid;
  v_service text;
begin
  select o.car_owner_id, o.service_type_id
    into v_owner, v_service
  from public.orders o
  where o.id = p_order_id
    and o.is_sos
    and o.status = 'pending'
  for update;

  if not found then
    return;
  end if;

  update public.orders
     set status = 'cancelled',
         provider_id = null,
         respond_deadline = null,
         updated_at = now()
   where id = p_order_id;

  update public.sos_dispatches
     set outcome = 'superseded',
         responded_at = coalesce(responded_at, now())
   where order_id = p_order_id
     and outcome = 'pending';

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'sos_failed',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select st.name_ar from public.service_types st where st.id = v_service)
    )
  );
end;
$$;

revoke all on function public._sos_fail(uuid) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 3) _sos_advance — قلب التوزيع: نافذة جديدة أو إعلان الفشل
--    * إن كان للطلب مزوّد ونافذته ما زالت حيّة: لا شيء.
--    * إن انتهت نافذته: تُقفل expired، ثم محاولة تالية أو فشل.
--    * إن كان provider_id = null (رفض): محاولة تالية مباشرة.
--    * قفل الصف (for update) يمنع سباق cron مع ضغطة الرفض/القبول.
-- -----------------------------------------------------------------------------
create or replace function public._sos_advance(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order    public.orders;
  v_attempt  integer;
  v_excluded uuid[];
  v_pick     record;
  v_expires  timestamptz;
begin
  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if v_order.id is null or not v_order.is_sos or v_order.status <> 'pending' then
    return;
  end if;

  if v_order.provider_id is not null then
    -- إقفال العرض المنتهي (إن كان منتهياً ولم يُحسم بعد).
    update public.sos_dispatches
       set outcome = 'expired',
           responded_at = now()
     where order_id = p_order_id
       and provider_id = v_order.provider_id
       and outcome = 'pending'
       and expires_at <= now();

    -- عرض حيّ قائم: لا نزعج مزوّداً آخر بنفس الوقت.
    if exists (
      select 1
        from public.sos_dispatches sd
       where sd.order_id = p_order_id
         and sd.provider_id = v_order.provider_id
         and sd.outcome = 'pending'
         and sd.expires_at > now()
    ) then
      return;
    end if;
  end if;

  select coalesce(max(sd.attempt), 0)
    into v_attempt
    from public.sos_dispatches sd
   where sd.order_id = p_order_id;

  -- محاولتان فقط (قرار منتج). الثالثة غير موجودة.
  if v_attempt >= 2 then
    perform public._sos_fail(p_order_id);
    return;
  end if;

  select coalesce(array_agg(sd.provider_id), '{}'::uuid[])
    into v_excluded
    from public.sos_dispatches sd
   where sd.order_id = p_order_id;

  select * into v_pick
  from public._sos_pick_provider(
         v_order.latitude, v_order.longitude, v_order.service_type_id, v_excluded
       )
  limit 1;

  if v_pick.provider_id is null then
    perform public._sos_fail(p_order_id);
    return;
  end if;

  v_expires := now() + interval '120 seconds';

  insert into public.sos_dispatches (
    order_id, attempt, provider_id, score, score_breakdown, expires_at
  ) values (
    p_order_id, v_attempt + 1, v_pick.provider_id, v_pick.score,
    v_pick.breakdown, v_expires
  );

  update public.orders
     set provider_id = v_pick.provider_id,
         respond_deadline = v_expires,
         updated_at = now()
   where id = p_order_id;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_pick.provider_id,
    p_order_id,
    'sos_request',
    jsonb_build_object(
      'service_type_id', v_order.service_type_id,
      'service_name', (select st.name_ar from public.service_types st
                        where st.id = v_order.service_type_id),
      'problem', v_order.notes,
      'distance_meters', v_pick.distance_meters,
      'expires_at', v_expires,
      'attempt', v_attempt + 1
    )
  );
end;
$$;

revoke all on function public._sos_advance(uuid) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 4) sos_fallback_providers — أرقام أوناش مسجّلة (خيار أخير بلا مزوّد متاح)
--    قرار منتج صريح: عند نفاد المحاولتين يعرض العميل أرقام مزوّدي الونش
--    المسجّلين في التطبيق (حتى لو offline) ليتصل بهم بنفسه. وهذا لا يوسّع
--    تعرّض بيانات المزوّد: get_nearest_providers يعيد phone_number بالفعل
--    لكل مستخدم مصادَق (M-C المعتمد).
-- -----------------------------------------------------------------------------
create or replace function public.sos_fallback_providers(
  p_latitude double precision,
  p_longitude double precision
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
  where v.services @> array['crane']
    and v.phone_number is not null
    and public.earth_distance(
          public.ll_to_earth(p_latitude, p_longitude),
          public.ll_to_earth(v.latitude, v.longitude)
        ) <= 50000
  order by distance_meters asc
  limit 5;
$$;

revoke all on function public.sos_fallback_providers(double precision, double precision)
  from public, anon;
grant execute on function public.sos_fallback_providers(double precision, double precision)
  to authenticated;

-- -----------------------------------------------------------------------------
-- 5) sos_status — الحالة الموحّدة (العميل والمزوّد)
--    * المالك أو المزوّد الحالي فقط (غير ذلك ORDER_NOT_FOUND_OR_FORBIDDEN).
--    * provider.phone_number يظهر للمالك فقط بعد القبول (status='confirmed')،
--      وهو نفس لحظة فتح الرقم للمزوّد عبر get_order_contact.
--    * fallback يُحسب فقط عند الفشل، لا في كل استطلاع.
-- -----------------------------------------------------------------------------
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
        from public.sos_fallback_providers(v_order.latitude, v_order.longitude) f
      ), '[]'::jsonb)
      else '[]'::jsonb
    end
  );
end;
$$;

revoke all on function public.sos_status(uuid) from public, anon;
grant execute on function public.sos_status(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 6) sos_preview — ما سيراه العميل ويوافق عليه قبل الإرسال
--    لا يُنشئ أي صف. عند عدم وجود مزوّد مؤهل يعيد provider = null مع قائمة
--    الأرقام البديلة (fallback) حتى تعرض الشاشة الخيار الأخير فوراً.
-- -----------------------------------------------------------------------------
create or replace function public.sos_preview(
  p_latitude double precision,
  p_longitude double precision
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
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
  from public._sos_pick_provider(p_latitude, p_longitude, 'crane', '{}'::uuid[])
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
        from public.sos_fallback_providers(p_latitude, p_longitude) f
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

revoke all on function public.sos_preview(double precision, double precision)
  from public, anon;
grant execute on function public.sos_preview(double precision, double precision)
  to authenticated;

-- -----------------------------------------------------------------------------
-- 7) request_sos — موافقة العميل النهائية: إنشاء الطلب + العرض الأول
--    * يتحقق: الجلسة/الدور/توثيق الهاتف/صحة الموقع/عدم وجود طلب نشط.
--    * لقطة السيارة من الكتالوج كما في create_order_for_provider (نفس أعمدة
--      orders الإلزامية).
--    * offered_price = null: التطبيق مجرد موصّل، لا سعر من المنصة.
--    * respond_deadline يُفرض null بواسطة trigger الإدراج؛ يُضبط بعد الإدراج.
-- -----------------------------------------------------------------------------
create or replace function public.request_sos(
  p_latitude double precision,
  p_longitude double precision,
  p_problem text default null,
  p_address_text text default null,
  p_vehicle_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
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
  v_service     text;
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

  -- لا نجدة جديدة فوق طلب نشط (نفس قاعدة زر SOS في الرئيسية).
  if exists (
    select 1 from public.orders o
     where o.car_owner_id = v_owner
       and o.status in ('pending'::public.order_status,
                        'priced'::public.order_status,
                        'confirmed'::public.order_status)
  ) then
    raise exception 'ACTIVE_ORDER_EXISTS';
  end if;

  select st.name_ar into v_service
  from public.service_types st
  where st.id = 'crane';

  if v_service is null then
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
  from public._sos_pick_provider(p_latitude, p_longitude, 'crane', '{}'::uuid[])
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
    v_owner, v_pick.provider_id, 'crane', 'pending',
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
      'service_type_id', 'crane',
      'service_name', v_service,
      'problem', v_problem,
      'distance_meters', v_pick.distance_meters,
      'expires_at', v_expires,
      'attempt', 1
    )
  );

  return public.sos_status(v_id);
end;
$$;

revoke all on function public.request_sos(double precision, double precision, text, text, uuid)
  from public, anon;
grant execute on function public.request_sos(double precision, double precision, text, text, uuid)
  to authenticated;

-- -----------------------------------------------------------------------------
-- 8) sos_accept — قبول المزوّد
--    status pending → confirmed هو نفس الانتقال الذي يعتمده get_order_contact،
--    فيرى المزوّد رقم العميل فوراً بلا أي تعديل على سياسة الهاتف.
--    لو سبقه مالك آخر لمزوّد أصبح مشغولاً (unique violation) نوزّع على غيره
--    ونعيد الطلب بحالته الجديدة بدل خطأ خام.
-- -----------------------------------------------------------------------------
create or replace function public.sos_accept(
  p_order_id uuid,
  p_eta_minutes integer default null
)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row   public.orders;
  v_owner uuid;
  v_service text;
begin
  select * into v_row
  from public.orders
  where id = p_order_id
  for update;

  if v_row.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if not v_row.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;
  if auth.uid() is null or v_row.provider_id is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_row.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING';
  end if;
  if p_eta_minutes is not null and (p_eta_minutes < 1 or p_eta_minutes > 180) then
    raise exception 'INVALID_ETA';
  end if;
  if v_row.respond_deadline is not null and v_row.respond_deadline <= now() then
    raise exception 'SOS_OFFER_EXPIRED';
  end if;

  v_owner := v_row.car_owner_id;
  v_service := v_row.service_type_id;

  begin
    update public.orders
       set status = 'confirmed',
           eta_minutes = p_eta_minutes,
           respond_deadline = null,
           updated_at = now()
     where id = p_order_id
     returning * into v_row;
  exception when unique_violation then
    -- المزوّد صار مشغولاً بطلب آخر في نفس اللحظة: لا تفشل النجدة كلها.
    update public.sos_dispatches
       set outcome = 'failed',
           responded_at = now()
     where order_id = p_order_id
       and provider_id = auth.uid()
       and outcome = 'pending';

    update public.orders
       set provider_id = null,
           respond_deadline = now(),
           updated_at = now()
     where id = p_order_id;

    perform public._sos_advance(p_order_id);

    select * into v_row from public.orders where id = p_order_id;
    return v_row;
  end;

  update public.sos_dispatches
     set outcome = 'accepted',
         responded_at = now(),
         phone_released_at = now()
   where order_id = p_order_id
     and provider_id = auth.uid()
     and outcome = 'pending';

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'sos_accepted',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select st.name_ar from public.service_types st where st.id = v_service),
      'eta_minutes', p_eta_minutes,
      'provider_id', auth.uid()
    )
  );

  return v_row;
end;
$$;

revoke all on function public.sos_accept(uuid, integer) from public, anon;
grant execute on function public.sos_accept(uuid, integer) to authenticated;

-- -----------------------------------------------------------------------------
-- 9) sos_decline — رفض المزوّد ثم التوزيع الفوري على التالي
-- -----------------------------------------------------------------------------
create or replace function public.sos_decline(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order public.orders;
begin
  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if not v_order.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;
  if auth.uid() is null or v_order.provider_id is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_order.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING';
  end if;

  update public.sos_dispatches
     set outcome = 'declined',
         responded_at = now()
   where order_id = p_order_id
     and provider_id = auth.uid()
     and outcome = 'pending';

  update public.orders
     set provider_id = null,
         respond_deadline = now(),
         updated_at = now()
   where id = p_order_id;

  perform public._sos_advance(p_order_id);
end;
$$;

revoke all on function public.sos_decline(uuid) from public, anon;
grant execute on function public.sos_decline(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 10) sos_cancel — إلغاء العميل قبل القبول
-- -----------------------------------------------------------------------------
create or replace function public.sos_cancel(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order   public.orders;
  v_service text;
begin
  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if not v_order.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;
  if auth.uid() is null or v_order.car_owner_id is distinct from auth.uid() then
    raise exception 'NOT_OWNER';
  end if;
  if v_order.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING';
  end if;

  v_service := v_order.service_type_id;

  update public.orders
     set status = 'cancelled',
         respond_deadline = null,
         updated_at = now()
   where id = p_order_id;

  update public.sos_dispatches
     set outcome = 'superseded',
         responded_at = coalesce(responded_at, now())
   where order_id = p_order_id
     and outcome = 'pending';

  if v_order.provider_id is not null then
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_order.provider_id,
      p_order_id,
      'sos_cancelled',
      jsonb_build_object(
        'service_type_id', v_service,
        'service_name', (select st.name_ar from public.service_types st where st.id = v_service),
        'by', 'owner'
      )
    );
  end if;
end;
$$;

revoke all on function public.sos_cancel(uuid) from public, anon;
grant execute on function public.sos_cancel(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 11) sos_provider_withdraw — انسحاب المزوّد بعد القبول (مسموح + تنبيه العميل)
--     لا يُعاد التوزيع تلقائياً: العميل يعود لشاشة النجدة برسالة واضحة وأرقام
--     البدلاء، ويمكنه الضغط على الزر من جديد ليبدأ توزيعاً جديداً.
-- -----------------------------------------------------------------------------
create or replace function public.sos_provider_withdraw(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_row     public.orders;
  v_owner   uuid;
  v_service text;
begin
  select * into v_row
  from public.orders
  where id = p_order_id
  for update;

  if v_row.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if not v_row.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;
  if auth.uid() is null or v_row.provider_id is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_row.status <> 'confirmed' then
    raise exception 'NOT_CONFIRMED_OR_NOT_PROVIDER';
  end if;

  v_owner := v_row.car_owner_id;
  v_service := v_row.service_type_id;

  update public.orders
     set status = 'rejected_by_provider',
         respond_deadline = null,
         updated_at = now()
   where id = p_order_id
   returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'sos_provider_withdrew',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select st.name_ar from public.service_types st where st.id = v_service)
    )
  );

  return v_row;
end;
$$;

revoke all on function public.sos_provider_withdraw(uuid) from public, anon;
grant execute on function public.sos_provider_withdraw(uuid) to authenticated;

-- -----------------------------------------------------------------------------
-- 12) sos_cascade — شبكة الأمان كل 10 ثوانٍ
--     * يغلق النوافذ المنتهية ويوزّع على المزوّد التالي أو يعلن الفشل.
--     * يلتقط أيضاً حالات "provider_id = null" التي قد تنجم عن تعارض لحظي.
--     * for update skip locked: لا يتصادم مع ضغطات القبول/الرفض.
-- -----------------------------------------------------------------------------
create or replace function public.sos_cascade()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r       record;
  v_count integer := 0;
begin
  for r in
    select o.id
    from public.orders o
    where o.is_sos
      and o.status = 'pending'
      and (
        o.provider_id is null
        or o.respond_deadline is null
        or o.respond_deadline <= now()
      )
    order by o.created_at
    for update skip locked
  loop
    perform public._sos_advance(r.id);
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.sos_cascade() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'sos-cascade-every-10-seconds') then
    perform cron.unschedule('sos-cascade-every-10-seconds');
  end if;
end;
$$;

select cron.schedule(
  'sos-cascade-every-10-seconds',
  '10 seconds',
  'select public.sos_cascade();'
);

commit;

-- =============================================================================
-- VERIFICATION (قراءة فقط، بعد التطبيق)
-- =============================================================================
-- select proname, pg_get_function_identity_arguments(oid) args, prosecdef, proconfig
--   from pg_proc
--  where proname like '%sos%'
--    and pronamespace = 'public'::regnamespace
--  order by proname;
-- -- expect: prosecdef=true و proconfig={search_path=} للجميع
--
-- select p.proname,
--        has_function_privilege('authenticated', p.oid, 'execute') as anon_exec
--   from pg_proc p
--  where p.pronamespace='public'::regnamespace and p.proname like '%sos%';
-- -- expect: الدوال الداخلية (‎_‎sos_*) و sos_cascade = false
--
-- select jobid, jobname, schedule, command, active
--   from cron.job where jobname='sos-cascade-every-10-seconds';
--
-- -- اختبار يدوي داخل transaction + rollback:
-- begin;
-- select public.sos_preview(30.0444, 31.2357);
-- select public.request_sos(30.0444, 31.2357, 'عجلة مفرغة', 'التجمع', null);
-- rollback;
-- =============================================================================
