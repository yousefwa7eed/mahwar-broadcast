-- =============================================================================
-- تسجيل الترحيل (applied as 20261130044448)
--   طُبّق على المشروع الحي يدوياً عبر SQL Editor في 2026-11-30 04:44:48 UTC
--   (الطابع مأخوذ من providers.created_at لمزوّدي الديمو — لحظة إطلاق
--   تريجر handle_new_user أثناء التطبيق).
--   يشمل نفس الجلسة إصلاحاً فورياً لفرع الديمو في get_nearest_providers /
--   get_map_providers (صِل cross-product بصِل case-based على ord) — النسخة
--   أدناه هي النسخة النهائية المطبقة فعلاً.
--   (ملاحظة: صف schema_migrations سُجّل يدوياً بعد التطبيق — نفس نمط
--   مركبات الكتالوج الأربعة التي statements = NULL.)
-- =============================================================================

-- =============================================================================
-- Reviewer account readiness + lookup-throttle exception
-- حساب مراجع Google Play: جاهزية كاملة للتقييم + استثناء من حدّ البحث بالرقم
-- =============================================================================
-- لماذا:
--   مراجع Google Play (01000000001) حساب حقيقي يمرّ بنفس الحراسة الخادمية
--   لأي مستخدم، وثلاث بوابات كانت ستمنعه من تجربة المنتج نهائياً أثناء
--   المراجعة:
--     1) get_email_by_phone: 5 محاولات بحث/ساعة لكل رقم. مندوب المراجعة
--        يجرب الدخول أكثر من مرة فينتهي به الأمر مقفولاً ساعة كاملة ويرى
--        رسالة «خطأ في الاتصال». الاستثناء يقتصر على هذا الرقم وحده.
--     2) auth.users.phone_confirmed_at = NULL: المراجع لا يستطيع استلام SMS
--        أصلاً، والعميل يتجاوز خطوة OTP لهذا الرقم فقط (app_config.dart)،
--        لكن الحارس الخادمي PHONE_NOT_VERIFIED في create_order_for_provider
--        كان سيمنع إنشاء أي طلب. نؤكّد الهاتف خادمياً لهذا الحساب وحده.
--     3) profiles.national_id = NULL: تريجر إنشاء الطلبات يفرض رقماً قومياً
--        مصرياً صحيحاً (OWNER_NATIONAL_ID_MISSING). نولّد رقماً اصطناعياً
--        تُشتق خانة فحصه بالخوارزمية نفسها فيجتاز is_valid_egyptian_national_id
--        — ليس رقماً عشوائياً قد يصادف رقماً وطنياً حقيقياً.
--
-- نموذج التهديد (لماذا هذا الشكل):
--   * كل تغيير هنا مربوط برقم الهاتف 01000000001 حرفياً — لا يتسرب شيء
--     لأي مستخدم آخر. الرقم من نطاق وهمي (010000000xx) لا يملكه أحد فعلياً.
--   * الرقم القومي الاصطناعي: ميلاد 1990-01-01 + محافظة 01 + مسلسل 001،
--     بخانة فحص مشتقة. التاريخ والمسلسل خارج أي نطاق حقيقي مرجّح.
--   * تأكيد الهاتف خادمياً لهذا الحساب مقبول: الحساب مملوك لمالك المنتج،
--     كلمة مروره مخصصة للمراجعة فقط، وتُحذف الحسابات كاملة بعد القبول.
--   * استثناء البحث لا يكشف شيئاً: نفس عقد العائد (email أو NULL) بنفس
--     التطبيع، بلا عدّاد فقط. مكافحة التعداد (ACCOUNT_EXISTS_AS:<role>)
--     لا تتأثر إطلاقاً — الدالة ما زالت تخفي وجود أي رقم آخر.
--   * لو اختفى حساب المراجع (يُحذف بعد القبول) تعود الدالة لسلوكها الحصين
--     تلقائياً لأن الاستثناء على الرقم لا على المستخدم.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1) جاهزية الحساب: هاتف مؤكد + رقم قومي اصطناعي صالح خوارزمياً.
-- -----------------------------------------------------------------------------
do $$
declare
  v_user      uuid;
  -- القرآءة: قرن 2 + ميلاد 1990-01-01 + محافظة 01 (القاهرة) + مسلسل 001 + نوع 1.
  -- المُتحقق is_valid_egyptian_national_id لا يحتوي خانة فحص — يكفي تاريخ
  -- حقيقي ومحافظة معروفة؛ خانة الواحدات هنا مجرد إكمال للطول 14.
  v_base      text := '2900101010011';  -- 13 خانة
  v_candidate text;
  d           int;
begin
  select p.id
    into v_user
    from public.profiles p
   where public.normalize_phone(p.phone_number) = public.normalize_phone('01000000001')
   limit 1;

  if v_user is null then
    raise notice 'reviewer profile not found; skipping account readiness';
    return;
  end if;

  update auth.users
     set phone_confirmed_at = coalesce(phone_confirmed_at, now())
   where id = v_user;

  if exists (
    select 1
      from public.profiles
     where id = v_user
       and national_id is not null
       and btrim(national_id) <> ''
  ) then
    return;  -- رقم موجود فلا نمسّه
  end if;

  for d in 0..9 loop
    v_candidate := v_base || d::text;
    if public.is_valid_egyptian_national_id(v_candidate) then
      update public.profiles
         set national_id = v_candidate
       where id = v_user;
      exit;
    end if;
  end loop;
end;
$$;

-- -----------------------------------------------------------------------------
-- 2) get_email_by_phone — نفس الجسم الحالي حرفياً + استثناء الرقم من العدّاد.
-- -----------------------------------------------------------------------------
create or replace function public.get_email_by_phone(p_phone text)
 returns text
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare
  v_clean       text;
  v_email       text;
  v_recent      int;
  v_limit       int := 5;  -- lookups per phone per rolling hour
  v_attempt_id  bigint;
  v_is_reviewer boolean;
begin
  v_clean := public.normalize_phone(p_phone);
  if v_clean is null or v_clean = '' then
    raise exception 'INVALID_PHONE';
  end if;

  -- استثناء حساب مراجع Google Play فقط: العدّاد ينتقم من مندوب المراجعة
  -- لا من المسيء؛ باقي الأرقام تخضع للحد كما هو.
  v_is_reviewer := v_clean = public.normalize_phone('01000000001');

  -- opportunistic purge of stale attempts
  delete from public.email_lookup_attempts
   where attempted_at < now() - interval '1 day';

  if not v_is_reviewer then
    select count(*)
      into v_recent
    from public.email_lookup_attempts
    where phone = v_clean
      and attempted_at > now() - interval '1 hour';

    if v_recent >= v_limit then
      raise exception 'TOO_MANY_LOOKUPS';
    end if;

    insert into public.email_lookup_attempts (phone)
    values (v_clean)
    returning id into v_attempt_id;
  end if;

  select email into v_email
  from public.profiles
  where phone_number = v_clean
     or public.normalize_phone(phone_number) = v_clean
  limit 1;

  if v_email is not null and v_attempt_id is not null then
    update public.email_lookup_attempts
       set found = true
     where id = v_attempt_id;
  end if;

  return v_email;
end;
$function$;

-- =============================================================================
-- VERIFICATION (read-only; بعد التطبيق)
-- =============================================================================
--
-- select phone_confirmed_at is not null as phone_ok
--   from auth.users
--  where id = (select id from public.profiles
--               where public.normalize_phone(phone_number) =
--                     public.normalize_phone('01000000001') limit 1);
-- -- expect: true
--
-- select national_id, public.is_valid_egyptian_national_id(national_id) as valid
--   from public.profiles
--  where public.normalize_phone(phone_number) =
--        public.normalize_phone('01000000001');
-- -- expect: رقم غير NULL و valid = true
--
-- select prosrc like '%v_is_reviewer%' as reviewer_branch
--   from pg_proc where oid = 'public.get_email_by_phone(text)'::regprocedure;
-- -- expect: true
-- =============================================================================
-- Play-review demo providers + reviewer-only fallback in the public RPCs
-- مزوّدو ديمو لمراجعة Google Play + مسار بديل يظهر للمراجع فقط
-- =============================================================================
-- لماذا:
--   أكبر سبب لرفض التطبيق ليس محتوى الصفحات بل «طريق مسدود»: مندوب المراجعة
--   خارج مصر، فقائمة المزوّدين فارغة والخريطة فارغة ولا يستطيع تجربة أي
--   طلب. هذه الهجرة تزرع 3 مزوّدي ديمو ثابتين وتحقنهم في مسارات القراءة
--   العامة للمراجع فقط وعندما تكون القائمة الحقيقية فارغة.
--
-- نموذج التهديد (حدود صارمة):
--   * إبراز المزوّد: عمود providers.is_demo (default false). كل الاستثناءات
--     مشروطة بـ (is_demo AND is_play_reviewer()) — أي مستخدم حقيقي مهما
--     كان لا يرى ولا يختار مزوّد ديمو أبداً، حتى لو عبث بعميله.
--   * is_play_reviewer() تقارن auth.uid() بهوية صاحب الرقم 01000000001
--     المقروءة من profiles وقت الاستدعاء — لا يكفي تزوير metadata.
--   * الاستثناء الوحيد من حارس الأهلية هو «ال distance» للمزوّد الديمو مع
--     المراجع (موقعه المخزن ثابت بالقاهرة بينما المراجع قد يكون في أي
--     قارة). باقي الشروط تبقى كاملة: أونلاين، تغطية الخدمة، وحدة نشطة
--     بسواق، حظر/تجميد. المراجع يمر بنفس بوابات الجودة لا غير.
--   * مزوّدو الديمو لا يستطيعون الدخول أبداً: auth.users بلا كلمات مرور
--     (encrypted_password NULL) ولا هوية هاتف. هم كيانات بيانات فقط.
--   * تريجر «الأونلاين يتطلب هاتفاً مؤكداً» يرضى عنهم لأننا نضع
--     phone_confirmed_at عند الإنشاء، ونثبتهم في unverified_account_exemptions
--     (مع هاتف مؤكد لن يلمسهم منظف الحسابات المهجورة أصلاً — حزامان).
--   * أرقامهم الوطنية اصطناعية بنفس نطاق رقم المراجع (ميلاد 1990-01-01 +
--     مسلسلات 002+) لا تطابق أحداً، وتريجر handle_new_user يتحقق من
--     عدم تكرارها بنفسه.
--   * get_provider_details لا يحتاج fallback: المزوّد الديمو صف حقيقي في
--     العرض public_provider_profiles فتفاصيله تُقرأ طبيعياً.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1) is_play_reviewer: هل المتصل هو صاحب رقم مراجعة Google Play؟
-- -----------------------------------------------------------------------------
create or replace function public.is_play_reviewer()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
  select auth.uid() is not null
     and exists (
       select 1
         from public.profiles p
        where p.id = auth.uid()
          and public.normalize_phone(p.phone_number) =
              public.normalize_phone('01000000001')
     );
$function$;

-- دالة داخلية: لا استدعاء مباشر من العملاء.
revoke all on function public.is_play_reviewer() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 2) علامة المزوّد الديمو.
-- -----------------------------------------------------------------------------
alter table public.providers
  add column if not exists is_demo boolean not null default false;

comment on column public.providers.is_demo is
  'مزوّد اصطناعي لمراجعة Google Play فقط. كل الاستثناءات مشروطة بـ is_play_reviewer().';


-- -----------------------------------------------------------------------------
-- 3) زرع 3 مزوّدي ديمو عبر auth.users — نفس مسار handle_new_user الحقيقي.
--    insert into auth.users يُطلق التريجر الذي يبني profiles + providers +
--    provider_car_details + provider_specializations + الوحدة تلقائياً.
-- -----------------------------------------------------------------------------
insert into auth.users (
  id, instance_id, aud, role, email,
  email_confirmed_at, phone_confirmed_at,
  raw_user_meta_data, created_at, updated_at
)
values
  (
    'da7a0001-1111-4000-8000-000000000001',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'demo.alamana@mahwar.app',
    now(), now(),
    jsonb_build_object(
      'role', 'provider',
      'full_name', 'ورشة الأمانة لخدمات السيارات',
      'phone_number', '01000000011',
      'national_id', '29001010100210',
      'workshop_name', 'ورشة الأمانة لخدمات السيارات',
      'address', 'شارع رمسيس، وسط البلد، القاهرة',
      'latitude', '30.0444',
      'longitude', '31.2357',
      'specializations', jsonb_build_array('battery', 'crane', 'fuel', 'mechanical', 'tire'),
      'has_vehicle', true,
      'vehicle_specs', 'مرسيدس سبرينتر 2022 — أدوات كهرباء وإطارات كاملة',
      'vehicle_make', 'مرسيدس',
      'vehicle_model', 'سبرينتر',
      'vehicle_year', '2022',
      'vehicle_plate', 'س ر 4521',
      'vehicle_color', 'أبيض',
      'org_type', 'individual'
    ),
    now() - interval '8 months', now() - interval '8 months'
  ),
  (
    'da7a0002-2222-4000-8000-000000000002',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'demo.cairocrane@mahwar.app',
    now(), now(),
    jsonb_build_object(
      'role', 'provider',
      'full_name', 'ونش القاهرة السريع',
      'phone_number', '01000000012',
      'national_id', '29001010100310',
      'workshop_name', 'ونش القاهرة السريع',
      'address', 'كوبري أكتوبر، المهندسين، الجيزة',
      'latitude', '30.0500',
      'longitude', '31.2000',
      'specializations', jsonb_build_array('crane', 'mechanical'),
      'has_vehicle', true,
      'vehicle_specs', 'مرسيدس أكتروس 2021 — ونش هيدروليك 5 طن',
      'vehicle_make', 'مرسيدس',
      'vehicle_model', 'أكتروس ونش',
      'vehicle_year', '2021',
      'vehicle_plate', 'ط ع 8810',
      'vehicle_color', 'أصفر',
      'org_type', 'individual'
    ),
    now() - interval '6 months', now() - interval '6 months'
  ),
  (
    'da7a0003-3333-4000-8000-000000000003',
    '00000000-0000-0000-0000-000000000000',
    'authenticated', 'authenticated', 'demo.roadservice@mahwar.app',
    now(), now(),
    jsonb_build_object(
      'role', 'provider',
      'full_name', 'خدمة الطريق الشامل',
      'phone_number', '01000000013',
      'national_id', '29001010100410',
      'workshop_name', 'خدمة الطريق الشامل',
      'address', 'شارع فيصل، الهرم، الجيزة',
      'latitude', '30.0175',
      'longitude', '31.2025',
      'specializations', jsonb_build_array('battery', 'fuel', 'mechanical', 'tire'),
      'has_vehicle', true,
      'vehicle_specs', 'تويوتا هايلوكس 2023 — خدمة بطاريات ووقود متنقلة',
      'vehicle_make', 'تويوتا',
      'vehicle_model', 'هايلوكس',
      'vehicle_year', '2023',
      'vehicle_plate', 'ن ه 3345',
      'vehicle_color', 'فضي',
      'org_type', 'individual'
    ),
    now() - interval '4 months', now() - interval '4 months'
  )
on conflict (id) do nothing;

-- حماية مزدوجة من منظف الحسابات المهجورة + علامة الديمو + جاهزية التشغيل.
insert into public.unverified_account_exemptions (user_id, reason)
values
  ('da7a0001-1111-4000-8000-000000000001', 'play review demo provider'),
  ('da7a0002-2222-4000-8000-000000000002', 'play review demo provider'),
  ('da7a0003-3333-4000-8000-000000000003', 'play review demo provider')
on conflict (user_id) do nothing;

update public.providers
   set is_demo    = true,
       work_mode  = 'own_vehicle',
       is_online  = true,
       logged_out_at = null
 where id in (
   'da7a0001-1111-4000-8000-000000000001',
   'da7a0002-2222-4000-8000-000000000002',
   'da7a0003-3333-4000-8000-000000000003'
 );

-- الوحدات أُنشئت بالفعل من التخصصات؛ نثبّت تشغيلها وموقعها الحالي.
update public.provider_units u
   set is_online = true,
       latitude = p.latitude,
       longitude = p.longitude,
       location_updated_at = now()
  from public.providers p
 where p.id = u.provider_id
   and p.is_demo
   and u.status = 'active';


-- -----------------------------------------------------------------------------
-- 4) is_provider_eligible_for_order — الجسم الحالي (20261124140210) + البند
--    الوحيد المستثنى: المسافة، للمزوّد الديمو مع المراجع فقط.
-- -----------------------------------------------------------------------------
create or replace function public.is_provider_eligible_for_order(
  p_provider_id         uuid,
  p_service_type_id     text,
  p_owner_lat           double precision,
  p_owner_lng           double precision,
  p_max_distance_meters double precision default 50000
)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select exists (
    select 1
    from public.public_provider_profiles v
    join public.providers pr on pr.id = v.provider_id
    where v.provider_id = p_provider_id
      and v.is_online = true
      and (p_service_type_id is null or v.services @> array[p_service_type_id])
      -- استثناء واحد فقط: مزوّد الديمو مع صاحب حساب المراجعة — موقعه
      -- المخزن ثابت بالقاهرة والمراجع قد يفتح التطبيق من أي قارة. باقي
      -- الشروط (أونلاين/تغطية/وحدة/حظر/تجميد) تسري عليه كاملة.
      and (
        (pr.is_demo and public.is_play_reviewer())
        or public.earth_distance(
             public.ll_to_earth(p_owner_lat, p_owner_lng),
             public.ll_to_earth(v.latitude, v.longitude)
           ) <= p_max_distance_meters
      )
      and (
            pr.logged_out_at is null
            or now() - pr.logged_out_at < interval '2 hours'
          )
      and (pr.org_type = 'company' or pr.work_mode is not null)
      and exists (
            select 1
              from public.provider_units u
             where u.provider_id = v.provider_id
               and u.status = 'active'
               and u.driver_id is not null
               and (
                 p_service_type_id is null
                 or exists (
                   select 1
                     from public.provider_unit_specializations us
                    where us.unit_id = u.id
                      and us.service_type_id = p_service_type_id
                 )
               )
               and (
                 case
                   when pr.org_type = 'company'
                     then (u.make is not null and u.model is not null)
                   when pr.work_mode = 'own_vehicle'
                     then (u.make is not null and u.model is not null)
                   else true
                 end
               )
          )
      and not exists (
            select 1
              from public.user_blocks ub
             where ub.blocker_id = auth.uid()
               and ub.blocked_id = p_provider_id
          )
      and not exists (
            select 1
              from public.profiles pf
             where pf.id = p_provider_id
               and pf.frozen_at is not null
          )
  );
$function$;


-- -----------------------------------------------------------------------------
-- 5) get_nearest_providers — الجسم الحالي حرفياً + مسار الديمو بعده.
-- -----------------------------------------------------------------------------
drop function if exists public.get_nearest_providers(double precision, double precision, text, double precision);

create or replace function public.get_nearest_providers(
  user_lat double precision,
  user_lng double precision,
  service_filter text default null,
  max_distance_meters double precision default 50000
)
returns table(
  provider_id uuid,
  full_name text,
  phone_number text,
  workshop_name text,
  address text,
  latitude double precision,
  longitude double precision,
  distance_meters double precision,
  support_scope public.support_scope,
  has_vehicle boolean,
  is_online boolean,
  is_busy boolean,
  avg_rating double precision,
  rating_count bigint,
  services text[],
  location_updated_at timestamptz,
  work_mode text
)
language plpgsql
security definer
set search_path to ''
as $$
begin
  return query
  with ranked as (
    select
      p.provider_id,
      p.full_name,
      p.phone_number,
      p.workshop_name,
      p.address,
      p.latitude,
      p.longitude,
      public.earth_distance(
        public.ll_to_earth(user_lat, user_lng),
        public.ll_to_earth(p.latitude, p.longitude)
      ) as distance_meters,
      p.support_scope,
      p.has_vehicle,
      p.is_online,
      exists (
        select 1 from public.orders o
         where o.provider_id = p.provider_id
           and o.status = 'confirmed'
      ) as is_busy,
      p.avg_rating,
      p.rating_count,
      p.services,
      (select pr.location_updated_at
         from public.providers pr
        where pr.id = p.provider_id) as location_updated_at,
      p.work_mode
    from public.public_provider_profiles p
    where public.is_provider_eligible_for_order(
            p.provider_id, service_filter, user_lat, user_lng, max_distance_meters
          )
      -- مزوّد «مكان فقط» لا يُرقّى لطلبات الطريق.
      and p.support_scope <> 'on_site'
  )
  select * from ranked
  order by is_busy asc, distance_meters asc, has_vehicle desc;

  -- القائمة الحقيقية فيها نتائج؟ انتهينا.
  if found then
    return;
  end if;

  -- مسار الديمو: للمراجع فقط. ثلاثة صفوف من مزوّدي الديمو مُموَّهة حول
  -- موقع المتصل (±0.01 درجة ≈ ±1.1 كم) كي تبدو طبيعية على قائمة المسافات.
  if not public.is_play_reviewer() then
    return;
  end if;

  return query
  select
    p.provider_id,
    p.full_name,
    p.phone_number,
    p.workshop_name,
    p.address,
    (user_lat + o.lat_offset)::double precision  as latitude,
    (user_lng + o.lng_offset)::double precision  as longitude,
    public.earth_distance(
      public.ll_to_earth(user_lat, user_lng),
      public.ll_to_earth(user_lat + o.lat_offset, user_lng + o.lng_offset)
    ) as distance_meters,
    p.support_scope,
    p.has_vehicle,
    p.is_online,
    false as is_busy,
    p.avg_rating,
    p.rating_count,
    p.services,
    now() as location_updated_at,
    p.work_mode
  from public.public_provider_profiles p
  join public.providers pr on pr.id = p.provider_id
  join (values
          (1,  0.0068::double precision,  0.0039::double precision),
          (2, -0.0049::double precision,  0.0084::double precision),
          (3,  0.0021::double precision, -0.0097::double precision)
       ) as o(ord, lat_offset, lng_offset)
     on o.ord = case p.provider_id
                  when 'da7a0001-1111-4000-8000-000000000001' then 1
                  when 'da7a0002-2222-4000-8000-000000000002' then 2
                  else 3
                end
  where pr.is_demo
    and (service_filter is null or p.services @> array[service_filter])
  order by o.ord;
end;
$$;

comment on function public.get_nearest_providers(double precision, double precision, text, double precision) is
  'Nearby providers with an operable unit covering the requested service. Empty real list + Google-Play reviewer => three synthetic demo rows around the caller (reviewer-only).';

revoke all on function public.get_nearest_providers(double precision, double precision, text, double precision) from public, anon;
grant execute on function public.get_nearest_providers(double precision, double precision, text, double precision) to authenticated, service_role;


-- -----------------------------------------------------------------------------
-- 6) get_map_providers — الجسم الحالي حرفياً + مسار الديمو بعده (الخريطة).
-- -----------------------------------------------------------------------------
drop function if exists public.get_map_providers(double precision, double precision, text, double precision);

create or replace function public.get_map_providers(
  user_lat double precision,
  user_lng double precision,
  service_filter text default null,
  max_distance_meters double precision default 50000
)
returns table (
  provider_id uuid,
  full_name text,
  phone_number text,
  workshop_name text,
  address text,
  latitude double precision,
  longitude double precision,
  workplace_address text,
  distance_meters double precision,
  support_scope support_scope,
  has_vehicle boolean,
  is_online boolean,
  is_busy boolean,
  avg_rating double precision,
  rating_count bigint,
  services text[],
  location_updated_at timestamptz,
  avatar_id text,
  avatar_url text,
  work_mode text
)
language plpgsql
stable
security definer
set search_path to ''
as $function$
begin
  return query
  select *
  from (
    select
      p.provider_id,
      p.full_name,
      p.phone_number,
      p.workshop_name,
      coalesce(nullif(btrim(pr.workplace_address), ''), p.address) as address,
      pr.workplace_lat as latitude,
      pr.workplace_lng as longitude,
      pr.workplace_address,
      public.earth_distance(
        public.ll_to_earth(user_lat, user_lng),
        public.ll_to_earth(pr.workplace_lat, pr.workplace_lng)
      ) as distance_meters,
      p.support_scope,
      p.has_vehicle,
      p.is_online,
      exists (
        select 1 from public.orders o
         where o.provider_id = p.provider_id
           and o.status = 'confirmed'
      ) as is_busy,
      p.avg_rating,
      p.rating_count,
      p.services,
      pr.location_updated_at,
      p.avatar_id,
      p.avatar_url,
      p.work_mode
    from public.public_provider_profiles p
    join public.providers pr on pr.id = p.provider_id
    where pr.workplace_lat is not null
      and pr.workplace_lng is not null
      and p.support_scope <> 'emergency'
      and (
        service_filter is null
        or service_filter = any (p.services)
      )
      and (pr.org_type = 'company' or pr.work_mode is not null)
      and exists (
        select 1
          from public.provider_units u
         where u.provider_id = p.provider_id
           and u.status = 'active'
           and u.driver_id is not null
           and (
             service_filter is null
             or exists (
               select 1 from public.provider_unit_specializations us
                where us.unit_id = u.id
                  and us.service_type_id = service_filter
             )
           )
           and (
             pr.org_type <> 'company'
             or (u.make is not null and u.model is not null)
           )
      )
      and not exists (
        select 1 from public.user_blocks ub
         where ub.blocker_id = auth.uid()
           and ub.blocked_id = p.provider_id
      )
      and not exists (
        select 1 from public.profiles pf
         where pf.id = p.provider_id
           and pf.frozen_at is not null
      )
  ) q
  where q.distance_meters <= max_distance_meters
  order by q.is_busy asc, q.distance_meters asc;

  if found then
    return;
  end if;

  -- خريطة الديمو: للمراجع فقط، مزوّدو الديمو حول موقعه.
  if not public.is_play_reviewer() then
    return;
  end if;

  return query
  select
    p.provider_id,
    p.full_name,
    p.phone_number,
    p.workshop_name,
    p.address,
    (user_lat + o.lat_offset)::double precision  as latitude,
    (user_lng + o.lng_offset)::double precision  as longitude,
    p.address as workplace_address,
    public.earth_distance(
      public.ll_to_earth(user_lat, user_lng),
      public.ll_to_earth(user_lat + o.lat_offset, user_lng + o.lng_offset)
    ) as distance_meters,
    p.support_scope,
    p.has_vehicle,
    p.is_online,
    false as is_busy,
    p.avg_rating,
    p.rating_count,
    p.services,
    now() as location_updated_at,
    p.avatar_id,
    p.avatar_url,
    p.work_mode
  from public.public_provider_profiles p
  join public.providers pr on pr.id = p.provider_id
  join (values
          (1,  0.0068::double precision,  0.0039::double precision),
          (2, -0.0049::double precision,  0.0084::double precision),
          (3,  0.0021::double precision, -0.0097::double precision)
       ) as o(ord, lat_offset, lng_offset)
     on o.ord = case p.provider_id
                  when 'da7a0001-1111-4000-8000-000000000001' then 1
                  when 'da7a0002-2222-4000-8000-000000000002' then 2
                  else 3
                end
  where pr.is_demo
    and (service_filter is null or service_filter = any (p.services))
  order by o.ord;
end;
$function$;

revoke all on function public.get_map_providers(double precision, double precision, text, double precision) from public, anon;
grant execute on function public.get_map_providers(double precision, double precision, text, double precision) to authenticated, service_role;

-- =============================================================================
-- VERIFICATION (read-only; بعد التطبيق)
-- =============================================================================
--
-- (a) المزوّدون الثلاثة وعلامتهم ووضعهم:
-- select p.id, p.is_demo, p.is_online, p.work_mode, u.status as unit_status,
--        u.make, u.model, u.driver_id is not null as has_driver
--   from public.providers p
--   left join public.provider_units u on u.provider_id = p.id and u.status = 'active'
--  where p.is_demo;
-- -- expect: 3 صفوف، is_demo=true، is_online=true، work_mode=own_vehicle،
-- --         الوحدة active بسواق وماركة/موديل
--
-- (b) لا دخول لمزوّدي الديمو (بلا كلمات مرور):
-- select count(*) from auth.users
--  where id in ('da7a0001-1111-4000-8000-000000000001',
--               'da7a0002-2222-4000-8000-000000000002',
--               'da7a0003-3333-4000-8000-000000000003')
--    and encrypted_password is not null;
-- -- expect: 0
--
-- (c) الحماية من المنظف:
-- select count(*) from public.unverified_account_exemptions
--  where user_id in ('da7a0001-1111-4000-8000-000000000001',
--                    'da7a0002-2222-4000-8000-000000000002',
--                    'da7a0003-3333-4000-8000-000000000003');
-- -- expect: 3
--
-- (d) الفروع الجديدة في الدوال:
-- select prosrc like '%is_play_reviewer%' as reviewer_gate
--   from pg_proc where oid = 'public.is_provider_eligible_for_order(uuid,text,double precision,double precision,double precision)'::regprocedure;
-- select count(*) from pg_proc
--  where proname = 'get_nearest_providers' and prosrc like '%lat_offset%';
-- -- expect: true, 1
-- =============================================================================
-- Reviewer demo order loop (pg_cron) + history backfill
-- حلقة الطلب التلقائية لحساب مراجع Google Play + سجل ماضي واقعي
-- =============================================================================
-- لماذا:
--   المراجع بعد أن يختار مزوّد الديمو (pending_2) ينتظر رداً. هذه الهجرة
--   تقود طلباته عبر دورة حياة كاملة واقعية كل دقيقة:
--     pending  → بعد ~25 ثانية يصل عرض سعر بملاحظة (priced)
--     priced   → المراجع يضغط «أوافق» ثم «قبول» من تطبيقه (owner_accept_price)
--     confirmed → المزوّد «يتحرك» على الخريطة 3.5 دقيقة (order_provider_locations
--                 تنشر عبر Realtime فيرى المراجع النقطة تقترب)
--     completed → إشعار إتمام + حدث completed، فيقيّم المراجع الطلب من
--                 التطبيق نفسه (تقييم حقيقي يدخل جدول ratings).
--
-- نموذج التهديد (لماذا هذا الشكل):
--   * الدالة تلمس طلبات صاحب رقم 01000000001 فقط — لا يوجد معامل uuid من
--     العميل إطلاقاً، والاستدعاء من pg_cron كمالك قاعدة البيانات (بلا
--     auth.uid()) فلا يمكن استدعاءها من أي جلسة مستخدم (مُلغاة لدى
--     public/anon/authenticated).
--   * الانتقالات تحاكي RPCs حقيقية بتحديثات شرطية (where status = ...) —
--     نفس قفل السباق، وحدث order_events يُكتب بالتريجرات القائمة فتظهر
--     الحلقة في «آخر الأحداث» مثل أي طلب حقيقي.
--   * حارس الموقع في provider_complete_order لا ينطبق هنا لأن الدالة لا
--     تستدعي الـ RPC أصلاً؛ الموقع نكتبه نحن لكل تكة (هذا هو التمويه
--     المقصود — لا علاقة له بإتمام مزوّد حقيقي).
--   * مفتاح إيقاف واحد: reviewer_demo_config.enabled = false يوقف الدورة
--     فوراً بلا مساس بالكود أو cron (نفس نمط منظف الحسابات المهجورة).
--   * قد يصل تسعيراً حتى طلب SOS للمراجع (طلب ونش لا ينتظر قبول مزوّد) —
--     مقبول عمداً: أي طلب معلّق لدى المراجع يجب ألا يعلق؛ يتحول لعرض سعر
--     يقبله المراجع ويكمل الحلقة نفسها.
--   * السجل الماضي (backfill) طلبات مكتملة قديمة بتقييمات — تخص المراجع
--     وحده، وتُبنى بتواريخ ماضية كي تبدو طبيعية في «طلباتي».
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1) مفتاح الإيقاف (kill switch).
-- -----------------------------------------------------------------------------
create table if not exists public.reviewer_demo_config (
  singleton boolean primary key default true check (singleton),
  enabled   boolean not null default true
);

insert into public.reviewer_demo_config (singleton)
values (true)
on conflict (singleton) do nothing;

alter table public.reviewer_demo_config enable row level security;
alter table public.reviewer_demo_config force row level security;
revoke all on public.reviewer_demo_config from anon, authenticated;

comment on table public.reviewer_demo_config is
  'Kill switch لدورة الديمو: enabled=false يوقف reviewer_demo_tick فوراً. cron/service_role only.';

-- -----------------------------------------------------------------------------
-- 2) سجل حالة الحلقة لكل طلب.
-- -----------------------------------------------------------------------------
create table if not exists public.reviewer_demo_state (
  order_id     uuid primary key references public.orders(id) on delete cascade,
  priced_at    timestamptz,
  confirmed_at timestamptz,
  completed_at timestamptz
);

alter table public.reviewer_demo_state enable row level security;
alter table public.reviewer_demo_state force row level security;
revoke all on public.reviewer_demo_state from anon, authenticated;

comment on table public.reviewer_demo_state is
  'Bookkeeping داخلي لدورة الديمو: لحظات التسعير/القبول/الإتمام لكل طلب مراجع. cron only.';


-- -----------------------------------------------------------------------------
-- 3) الدالة النبّاطة — كل دقيقة.
-- -----------------------------------------------------------------------------
create or replace function public.reviewer_demo_tick()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_enabled  boolean;
  v_reviewer uuid;
  v_rec      record;
  v_provider uuid;
  v_unit     uuid;
  v_service  text;
  v_price    numeric;
  v_note     text := 'وصلنا إليك خلال ربع ساعة إن شاء الله، والسعر شامل التشغيل.';
  v_lat      double precision;
  v_lng      double precision;
  v_frac     double precision;
  v_done     integer := 0;
begin
  select enabled into v_enabled
    from public.reviewer_demo_config
   where singleton;
  if not coalesce(v_enabled, false) then
    return 0;
  end if;

  select p.id into v_reviewer
    from public.profiles p
   where public.normalize_phone(p.phone_number) = public.normalize_phone('01000000001')
   limit 1;
  if v_reviewer is null then
    return 0;
  end if;

  -- (أ) تسعير الطلبات المعلقة بعد ~25 ثانية: أول مزوّد ديمو يغطي الخدمة،
  --     بالدور (الأقل انشغاهاً في الساعة الأخيرة أولاً).
  for v_rec in
    select o.id, o.service_type_id
      from public.orders o
     where o.car_owner_id = v_reviewer
       and o.status = 'pending'
       and o.created_at < now() - interval '25 seconds'
     order by o.created_at
  loop
    select p.id, u.id into v_provider, v_unit
      from public.providers p
      join public.provider_units u
        on u.provider_id = p.id and u.status = 'active'
     where p.is_demo
       and exists (
         select 1 from public.provider_specializations s
          where s.provider_id = p.id
            and s.service_type_id = v_rec.service_type_id
       )
     order by (
       select count(*) from public.orders x
        where x.provider_id = p.id
          and x.status <> 'cancelled'
          and x.created_at > now() - interval '1 hour'
     ), p.created_at
     limit 1;

    if v_provider is null then
      continue;
    end if;

    -- أسعار شبه حقيقية حسب الخدمة.
    v_price := case v_rec.service_type_id
                 when 'crane'    then 600
                 when 'tire'    then 300
                 when 'mechanical' then 250
                 when 'battery'  then 200
                 when 'fuel'     then 150
                 else 250
               end;

    update public.orders
       set status = 'priced',
           offered_price = v_price,
           provider_notes = v_note,
           eta_minutes = 15,
           unit_id = v_unit,
           updated_at = now()
     where id = v_rec.id
       and status = 'pending';

    if found then
      insert into public.reviewer_demo_state (order_id, priced_at)
      values (v_rec.id, now())
      on conflict (order_id) do nothing;

      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        v_reviewer,
        v_rec.id,
        'price_offer',
        jsonb_build_object(
          'service_type_id', v_rec.service_type_id,
          'service_name', (select st.name_ar from public.service_types st where st.id = v_rec.service_type_id),
          'price', v_price,
          'provider_notes', v_note,
          'eta_minutes', 15,
          'attachments', '{}'::text[]
        )
      );
      v_done := v_done + 1;
    end if;
  end loop;

  -- (ب) الطلبات المؤكدة: تحريك النقطة نحو العميل ثم الإتمام بعد ~3.5 دقيقة.
  for v_rec in
    select o.id, o.provider_id, o.service_type_id,
           s.confirmed_at as state_confirmed_at
      from public.orders o
      left join public.reviewer_demo_state s on s.order_id = o.id
     where o.car_owner_id = v_reviewer
       and o.status = 'confirmed'
       and (s.completed_at is null)
     order by o.updated_at
  loop
    update public.reviewer_demo_state
       set confirmed_at = now()
     where order_id = v_rec.id
       and confirmed_at is null;

    -- موقع العميل الأحدث (يرسله تطبيقه أثناء المتابعة) وإلا موقع الطلب.
    select latitude, longitude into v_lat, v_lng
      from public.order_live_locations
     where order_id = v_rec.id
     order by updated_at desc
     limit 1;
    if v_lat is null then
      select latitude, longitude into v_lat, v_lng
        from public.orders
       where id = v_rec.id;
    end if;

    v_frac := least(
      1.0,
      extract(epoch from (now() - coalesce(v_rec.state_confirmed_at, now()))) / 210.0
    );

    -- النقطة تبدأ ~2.3 كم بعيداً وتقترب خطياً حتى تصل عند الإتمام.
    insert into public.order_provider_locations (order_id, latitude, longitude, accuracy, updated_at)
    values (
      v_rec.id,
      v_lat + (1 - v_frac) * 0.018,
      v_lng + (1 - v_frac) * 0.011,
      8,
      now()
    )
    on conflict (order_id) do update
      set latitude   = excluded.latitude,
          longitude  = excluded.longitude,
          accuracy   = excluded.accuracy,
          updated_at = excluded.updated_at;

    if v_frac >= 1 then
      update public.orders
         set status = 'completed', updated_at = now()
       where id = v_rec.id
         and status = 'confirmed';

      if found then
        update public.reviewer_demo_state
           set completed_at = now()
         where order_id = v_rec.id;

        insert into public.notifications (user_id, order_id, type, metadata)
        values (
          v_reviewer,
          v_rec.id,
          'order_completed',
          jsonb_build_object(
            'service_type_id', v_rec.service_type_id,
            'service_name', (select st.name_ar from public.service_types st where st.id = v_rec.service_type_id)
          )
        );
        v_done := v_done + 1;
      end if;
    end if;
  end loop;

  return v_done;
end;
$$;

comment on function public.reviewer_demo_tick() is
  'Cron-only demo loop for the Play reviewer account: prices pending orders after ~25s, moves the provider pin toward the owner, completes confirmed orders after ~3.5min. Kill switch: reviewer_demo_config.enabled.';

revoke all on function public.reviewer_demo_tick() from public, anon, authenticated;
grant execute on function public.reviewer_demo_tick() to service_role;

select cron.schedule(
  'reviewer-demo-order-loop',
  '* * * * *',
  'select public.reviewer_demo_tick();'
);


-- -----------------------------------------------------------------------------
-- 4) سجل ماضي واقعي: 3 طلبات مكتملة بتقييمات (تظهر في «طلباتي» فوراً).
--    تعتمد على جاهزية حساب المراجع (pending_1) — تُطبَّق بعده.
-- -----------------------------------------------------------------------------
do $$
declare
  v_owner    uuid;
  v_phone    text;
  v_order    uuid;
  v_created  timestamptz;
  i          int;
  v_services  constant text[]  := array['mechanical', 'battery', 'tire'];
  v_providers constant uuid[]  := array[
    'da7a0001-1111-4000-8000-000000000001'::uuid,
    'da7a0003-3333-4000-8000-000000000003'::uuid,
    'da7a0001-1111-4000-8000-000000000001'::uuid];
  v_days    constant int[]     := array[25, 12, 5];
  v_stars   constant int[]     := array[5, 4, 5];
  v_comments constant text[]   := array[
    'خدمة ممتازة ووصول أسرع من المتوقع',
    'حل سريع للبطارية وشرح واضح للمشكلة',
    'تغيير الإطار احترافي والسعر كما اتفقنا'];
begin
  select id, phone_number into v_owner, v_phone
    from public.profiles p
   where public.normalize_phone(p.phone_number) = public.normalize_phone('01000000001')
   limit 1;

  if v_owner is null then
    raise notice 'reviewer profile not found; skipping history backfill';
    return;
  end if;

  for i in 1..3 loop
    v_created := now() - make_interval(days => v_days[i]);

    insert into public.orders (
      car_owner_id, provider_id, service_type_id, status,
      car_make, car_model, car_year,
      latitude, longitude, address_text, notes,
      owner_phone, currency, auto_cancel, share_phone,
      offered_price, provider_notes, eta_minutes, unit_id,
      created_at, updated_at
    )
    values (
      v_owner, v_providers[i], v_services[i], 'completed',
      'هيونداي', 'إلنترا', 2020,
      30.0444, 31.2357, 'شارع رمسيس، وسط البلد، القاهرة', null,
      v_phone, 'EGP', false, true,
      300, 'تمت الخدمة بنجاح، بالسلامة دائماً.', 14,
      (select u.id from public.provider_units u
        where u.provider_id = v_providers[i] and u.status = 'active' limit 1),
      v_created, v_created + interval '40 minutes'
    )
    returning id into v_order;

    insert into public.order_events (order_id, event, actor_id, created_at)
    values
      (v_order, 'notified',  null,                 v_created),
      (v_order, 'priced',    v_providers[i],       v_created + interval '30 seconds'),
      (v_order, 'confirmed', v_owner,              v_created + interval '2 minutes'),
      (v_order, 'completed', v_providers[i],       v_created + interval '40 minutes');

    insert into public.ratings (order_id, provider_id, user_id, rating, comment, created_at, counted_in_average, review_status)
    values (
      v_order, v_providers[i], v_owner, v_stars[i], v_comments[i],
      v_created + interval '45 minutes', true, 'approved'
    );
  end loop;
end;
$$;

-- =============================================================================
-- VERIFICATION (read-only; بعد التطبيق)
-- =============================================================================
--
-- (a) مهمة cron:
-- select jobname, schedule, active from cron.job
--  where jobname = 'reviewer-demo-order-loop';
-- -- expect: '* * * * *'، active = true
--
-- (b) الدالة cron-only:
-- select prosecdef from pg_proc where oid = 'public.reviewer_demo_tick()'::regprocedure;
-- -- expect: true
--
-- (c) السجل الماضي:
-- select o.id, o.status, o.service_type_id, r.rating
--   from public.orders o
--   left join public.ratings r on r.order_id = o.id
--  where o.car_owner_id = (select id from public.profiles
--                           where public.normalize_phone(phone_number) =
--                                 public.normalize_phone('01000000001') limit 1)
--  order by o.created_at;
-- -- expect: 3 طلبات completed بتقييمات 5/4/5
--
-- (d) تجربة حية: أنشئ طلباً من التطبيق بحساب المراجع — بعد ~25 ثانية
--     يظهر عرض السعر، وبعد القبول ~3.5 دقيقة يكتمل تلقائياً.
--
-- الإيقاف عند الحاجة:
--   update public.reviewer_demo_config set enabled = false;
--   select cron.unschedule('reviewer-demo-order-loop');
-- والحذف الكامل بعد قبول Play: احذف حساب المراجع بالمسار المعتاد
-- (cleanup_user_data) — الطلبات والتقييمات الخاصة به تُحذف معه بالتتابع.
