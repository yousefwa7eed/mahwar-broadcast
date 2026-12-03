-- =============================================================================
-- order_offers_logic — منطق التوزيع: العرض المتتابع، القبول/الرفض، الإسناد اليدوي
--
-- ⚠️ مسودة غير مُطبَّقة على المشروع الحي بعد.
--    يُطبَّق بعد order_offers_schema.sql في نفس الجلسة، ثم يُعاد تسمية
--    الملفين إلى نسخ ترحيل حقيقية بالطابع الفعلي للتطبيق.
--
-- الآلة كما اتُّفق عليها:
--   auto  : طلب المؤسسة يُعرض على وحدة واحدة في المرة، 2 دقيقة لكل عرض،
--           ولو رفض السواق أو انتهى العرض انتقل تلقائياً للوحدة التالية
--           بالدور (الأقل استلاماً في 24 ساعة، ثم الأقدم عرضاً، ثم الأقرب).
--           لو انتهى الكل → إشعار للمدير (offer_exhausted) ويكمل يدوياً.
--   manual: الطلب يصل للمدير أولاً، وهو يسنده لوحدة واحدة (عرض 2 دقيقة).
--           رفض السواق/انتهاء العرض يرجع للمدير (offer_rejected/offer_expired)
--           ويختار: إعادة إسناد أو رفض الطلب للمالك.
--
--   السعر/الوقت:
--     pricing_mode = 'org'    → المدير يحدد السعر والوقت قبل العرض؛
--                               السواق يستلم وينفذ فقط.
--     pricing_mode = 'driver' → السواق يقبل ويحدد السعر/الوقت في نفس القبول.
--
--   الثابت: المالك لا يؤكد سعراً إلا بعد ارتباط الطلب بوحدة (UNIT_NOT_ASSIGNED).
--
--   الطلب يبقى 'pending' طول مرحلة العروض في الوضعين؛ يتحول إلى 'priced'
--   مرة واحدة فقط لحظة قبول السواق — فلا يرى المالك سعراً قبل أن يصبح
--   هناك من سينفذ.
--
--   الأفراد (individual) لا يدخلون حلقة العروض: هم المدير والسواق معاً،
--   ومسارهم القديم (provider_set_price ثم owner_accept_price) يبقى كما هو.
-- =============================================================================


-- ---------------------------------------------------------------------------
-- 0) update_org_settings: يقبل auto وbroadcast (تطبيع للتوافق مع التطبيق القديم)
-- ---------------------------------------------------------------------------
create or replace function public.update_org_settings(
  p_dispatch_mode    text default null,
  p_pricing_mode     text default null,
  p_workshop_name    text default null,
  p_address          text default null,
  p_commercial_reg_no text default null,
  p_support_scope    text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org public.providers;
  v_scope public.support_scope;
  v_dispatch text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then raise exception 'NOT_PROVIDER'; end if;

  -- التطبيق القديم يرسل 'broadcast' — يُطبَّع إلى 'auto' بدل رفضه.
  v_dispatch := case p_dispatch_mode when 'broadcast' then 'auto' else p_dispatch_mode end;

  if v_dispatch is not null and v_dispatch not in ('manual', 'auto') then
    raise exception 'INVALID_DISPATCH_MODE';
  end if;
  if p_pricing_mode is not null and p_pricing_mode not in ('driver', 'org') then
    raise exception 'INVALID_PRICING_MODE';
  end if;
  if p_workshop_name is not null and btrim(p_workshop_name) = '' then
    raise exception 'INVALID_ORG_NAME';
  end if;
  if p_address is not null and btrim(p_address) = '' then
    raise exception 'INVALID_ORG_ADDRESS';
  end if;
  if p_commercial_reg_no is not null and btrim(p_commercial_reg_no) = '' then
    raise exception 'INVALID_COMMERCIAL_REG';
  end if;

  v_scope := v_org.support_scope;
  if p_support_scope is not null then
    v_scope := case lower(p_support_scope)
      when 'both' then 'both'::public.support_scope
      when 'emergency' then 'emergency'::public.support_scope
      when 'roadside' then 'emergency'::public.support_scope
      when 'on_site' then 'on_site'::public.support_scope
      else null
    end;
    if v_scope is null then raise exception 'INVALID_SUPPORT_SCOPE'; end if;
  end if;

  update public.providers
     set dispatch_mode = coalesce(v_dispatch, dispatch_mode),
         pricing_mode = coalesce(p_pricing_mode, pricing_mode),
         workshop_name = coalesce(nullif(btrim(p_workshop_name), ''), workshop_name),
         address = coalesce(nullif(btrim(p_address), ''), address),
         commercial_reg_no = case
           when org_type = 'company' then coalesce(nullif(btrim(p_commercial_reg_no), ''), commercial_reg_no)
           else null
         end,
         support_scope = v_scope
   where id = v_org.id;

  return public.get_my_org();
end;
$function$;

revoke all on function public.update_org_settings(text, text, text, text, text, text)
  from public, anon;
grant execute on function public.update_org_settings(text, text, text, text, text, text)
  to authenticated;


-- ---------------------------------------------------------------------------
-- 1) مساعدات داخلية
-- ---------------------------------------------------------------------------

-- الوحدة «مشغولة» لو عليها طلب سعّر ولم يُغلق بعد (priced) أو مؤكد.
-- لاحظ: الفهرس الفريد في orders يغطي confirmed فقط، لكن الوحدة المحجوزة
-- بسعر بانتظار موافقة المالك يجب ألا تُعرض على سواق آخر.
create or replace function public.order_offer_unit_is_free(
  p_unit_id uuid,
  p_exclude_order uuid default null
)
returns boolean
language sql
stable
security definer
set search_path to ''
as $function$
  select not exists (
    select 1
      from public.orders o
     where o.unit_id = p_unit_id
       and o.status in ('priced'::public.order_status, 'confirmed'::public.order_status)
       and (p_exclude_order is null or o.id <> p_exclude_order)
  );
$function$;

revoke all on function public.order_offer_unit_is_free(uuid, uuid)
  from public, anon, authenticated;

-- وصف مختصر للوحدة/السواق يُستخدم في إشعارات الرفض والانتهاء للمدير.
create or replace function public.order_offer_unit_summary(p_unit_id uuid)
returns jsonb
language sql
stable
security definer
set search_path to ''
as $function$
  select jsonb_build_object(
           'unit_id', u.id,
           'unit_label', u.label,
           'driver_id', u.driver_id,
           'driver_name', (select pf.full_name from public.profiles pf where pf.id = u.driver_id)
         )
    from public.provider_units u
   where u.id = p_unit_id;
$function$;

revoke all on function public.order_offer_unit_summary(uuid)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------------
-- 2) إغلاق العروض تلقائياً عندما يغادر الطلب مرحلة الانتظار
--    (إلغاء المالك، إلغاء إداري، انتهاء مهلة الرد…) — أمان صامت.
-- ---------------------------------------------------------------------------
create or replace function public.cancel_order_offers_on_close()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.status is distinct from old.status
     and new.status <> 'pending'::public.order_status then
    update public.order_offers
       set status = 'cancelled', responded_at = now()
     where order_id = new.id
       and status = 'offered';
  end if;
  return null;
end;
$function$;

revoke all on function public.cancel_order_offers_on_close()
  from public, anon, authenticated;

drop trigger if exists trg_cancel_order_offers_on_close on public.orders;
create trigger trg_cancel_order_offers_on_close
  after update of status on public.orders
  for each row execute function public.cancel_order_offers_on_close();

-- وحدة خرجت من الخدمة (offline / إيقاف / سحب سواق) وعليها عرض مفتوح:
-- يُلغى العرض ويصل المدير إشعار. لا نُقدّم العرض داخل التريجر: التريجر يمسك
-- قفل الوحدة، والتقديم يحتاج قفل الطلب — ترتيب عكسي عن القبول = احتمال deadlock.
-- المدير يستلم الإشعار ويكمل (إعادة إسناد يدوية أو رفض).
create or replace function public.cancel_unit_offers_when_unavailable()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_offer public.order_offers;
begin
  if new.status = 'active'
     and new.is_online
     and new.driver_id is not null then
    return null;
  end if;

  for v_offer in
    select * from public.order_offers
     where unit_id = new.id and status = 'offered'
     for update
  loop
    update public.order_offers
       set status = 'cancelled', responded_at = now(), reject_reason = 'unit_unavailable'
     where id = v_offer.id;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_offer.provider_id,
      v_offer.order_id,
      'offer_expired',
      jsonb_build_object(
        'reason', 'unit_offline',
        'unit_label', new.label,
        'driver_name', (select pf.full_name from public.profiles pf where pf.id = v_offer.driver_id)
      )
    );

    -- لا تقديم تلقائي من داخل التريجر (انظر تعليق الدالة أعلاه).
  end loop;

  return null;
end;
$function$;

revoke all on function public.cancel_unit_offers_when_unavailable()
  from public, anon, authenticated;

drop trigger if exists trg_cancel_unit_offers_when_unavailable on public.provider_units;
create trigger trg_cancel_unit_offers_when_unavailable
  after update of is_online, status, driver_id on public.provider_units
  for each row execute function public.cancel_unit_offers_when_unavailable();


-- ---------------------------------------------------------------------------
-- 3) عرض تلقائي على الوحدة التالية (auto)
--    لا يُستدعى من العميل — من الدوال الأخرى والـcron فقط.
--    يعيد معرّف العرض الجديد، أو null لو لا توجد وحدة مرشحة (ويُعلم المدير).
-- ---------------------------------------------------------------------------
create or replace function public.offer_order_to_next_unit(p_order_id uuid)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_order     public.orders%rowtype;
  v_candidate record;
  v_offer_id  uuid;
  v_expires   timestamptz := now() + interval '2 minutes';
  v_tries     integer := 0;
  v_service   text;
begin
  select * into v_order
    from public.orders
   where id = p_order_id
   for update;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  -- عرض فائت لم يمر عليه الـcron بعد: يُغلق قبل الجديد.
  update public.order_offers
     set status = 'expired', responded_at = now()
   where order_id = p_order_id
     and status = 'offered'
     and expires_at <= now();

  -- طلب غادر طور الانتظار، أو ارتبط بوحدة/سعر بالفعل: لا شيء نعرضه.
  if v_order.status <> 'pending'::public.order_status or v_order.unit_id is not null then
    return null;
  end if;

  select st.name_ar into v_service
    from public.service_types st
   where st.id = v_order.service_type_id;

  for v_candidate in
    select u.id,
           u.driver_id,
           u.label,
           coalesce(stats.accepted_24h, 0) as accepted_24h,
           stats.last_offered_at,
           public.earth_distance(
             public.ll_to_earth(v_order.latitude, v_order.longitude),
             public.ll_to_earth(u.latitude, u.longitude)
           ) as distance_m
      from public.provider_units u
      left join lateral (
        select count(*) filter (
                 where oo.status = 'accepted'
                   and oo.responded_at >= now() - interval '24 hours'
               ) as accepted_24h,
               max(oo.created_at) as last_offered_at
          from public.order_offers oo
         where oo.unit_id = u.id
      ) stats on true
     where u.provider_id = v_order.provider_id
       and u.status = 'active'
       and u.is_online
       and u.driver_id is not null
       and exists (
             select 1 from public.profiles pf
              where pf.id = u.driver_id and pf.frozen_at is null
           )
       and exists (
             select 1 from public.provider_unit_specializations us
              where us.unit_id = u.id
                and us.service_type_id = v_order.service_type_id
           )
       and public.order_offer_unit_is_free(u.id, p_order_id)
       -- كل وحدة تُعرض عليها نفس الطلب مرة واحدة فقط؛ الرفض ينتقل للتالي.
       and not exists (
             select 1 from public.order_offers oo
              where oo.order_id = p_order_id and oo.unit_id = u.id
           )
     order by coalesce(stats.accepted_24h, 0) asc,          -- الأقل استلاماً أولاً
              stats.last_offered_at asc nulls first,          -- الأقدم عرضاً أولاً
              public.earth_distance(
                public.ll_to_earth(v_order.latitude, v_order.longitude),
                public.ll_to_earth(u.latitude, u.longitude)
              ) asc nulls last,                               -- ثم الأقرب
              u.id
  loop
    v_tries := v_tries + 1;
    exit when v_tries > 50;

    -- قفل الوحدة يعادل قفلها أمام قبول متزامن لطلب آخر عليها.
    perform 1 from public.provider_units u2 where u2.id = v_candidate.id for update;

    if not public.order_offer_unit_is_free(v_candidate.id, p_order_id) then
      continue;
    end if;
    if exists (
      select 1 from public.provider_units u3
       where u3.id = v_candidate.id
         and (u3.status <> 'active' or not u3.is_online or u3.driver_id is null)
    ) then
      continue;
    end if;
    if exists (
      select 1 from public.order_offers oo
       where oo.unit_id = v_candidate.id and oo.status = 'offered'
    ) then
      continue;
    end if;

    begin
      insert into public.order_offers (
        order_id, provider_id, unit_id, driver_id, status, source, expires_at
      )
      values (
        p_order_id, v_order.provider_id, v_candidate.id, v_candidate.driver_id,
        'offered', 'auto', v_expires
      )
      returning id into v_offer_id;
    exception when unique_violation then
      -- وحدة استلمت عرضاً/طلباً في نفس اللحظة — التالي.
      continue;
    end;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_candidate.driver_id,
      p_order_id,
      'order_offer',
      jsonb_build_object(
        'service_type_id', v_order.service_type_id,
        'service_name', v_service,
        'source', 'auto',
        'unit_label', v_candidate.label,
        'expires_at', v_expires,
        'pricing_mode', coalesce(v_order.pricing_mode, 'driver'),
        'price', case when coalesce(v_order.pricing_mode, 'driver') = 'org'
                      then v_order.offered_price else null end,
        'workshop_name', (select p.workshop_name from public.providers p where p.id = v_order.provider_id)
      )
    );

    return v_offer_id;
  end loop;

  -- لا وحدة مؤهلة: المدير هو من يكمل (إسناد يدوي أو رفض).
  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_order.provider_id,
    p_order_id,
    'offer_exhausted',
    jsonb_build_object(
      'service_type_id', v_order.service_type_id,
      'service_name', v_service
    )
  );

  return null;
end;
$function$;

revoke all on function public.offer_order_to_next_unit(uuid)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------------
-- 4) عرض يدوي من المدير على وحدة محددة (source = manual)
-- ---------------------------------------------------------------------------
create or replace function public.create_manual_order_offer(
  p_order_id uuid,
  p_unit_id  uuid
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_order   public.orders%rowtype;
  v_unit    public.provider_units%rowtype;
  v_offer   uuid;
  v_expires timestamptz := now() + interval '2 minutes';
begin
  select * into v_order
    from public.orders
   where id = p_order_id
   for update;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.provider_id is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_order.status <> 'pending'::public.order_status then
    raise exception 'ORDER_NOT_ASSIGNABLE';
  end if;
  if v_order.unit_id is not null then
    raise exception 'ORDER_TAKEN';
  end if;
  if coalesce(v_order.pricing_mode, 'driver') = 'org'
     and (v_order.offered_price is null or v_order.offered_price <= 0) then
    raise exception 'ORDER_NOT_PRICED';
  end if;

  select * into v_unit
    from public.provider_units
   where id = p_unit_id and provider_id = auth.uid()
   for update;

  if v_unit.id is null then raise exception 'UNIT_NOT_FOUND'; end if;
  if v_unit.status <> 'active' then raise exception 'UNIT_NOT_ACTIVE'; end if;
  if v_unit.driver_id is null then raise exception 'UNIT_NO_DRIVER'; end if;
  if not v_unit.is_online then raise exception 'UNIT_NOT_AVAILABLE'; end if;
  if not exists (
    select 1 from public.profiles pf
     where pf.id = v_unit.driver_id and pf.frozen_at is null
  ) then
    raise exception 'UNIT_NOT_AVAILABLE';
  end if;
  if not exists (
    select 1 from public.provider_unit_specializations us
     where us.unit_id = v_unit.id
       and us.service_type_id = v_order.service_type_id
  ) then
    raise exception 'UNIT_SERVICE_MISMATCH';
  end if;
  if not public.order_offer_unit_is_free(v_unit.id, p_order_id) then
    raise exception 'UNIT_BUSY';
  end if;

  -- إعادة الإسناد تلغي أي عرض يدوي سابق مفتوح لنفس الطلب.
  update public.order_offers
     set status = 'cancelled', responded_at = now(), reject_reason = 'reassigned'
   where order_id = p_order_id and status = 'offered';

  begin
    insert into public.order_offers (
      order_id, provider_id, unit_id, driver_id, status, source, expires_at
    )
    values (
      p_order_id, v_order.provider_id, v_unit.id, v_unit.driver_id,
      'offered', 'manual', v_expires
    )
    returning id into v_offer;
  exception when unique_violation then
    raise exception 'UNIT_BUSY';
  end;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_unit.driver_id,
    p_order_id,
    'order_offer',
    jsonb_build_object(
      'service_type_id', v_order.service_type_id,
      'service_name', (select st.name_ar from public.service_types st where st.id = v_order.service_type_id),
      'source', 'manual',
      'unit_label', v_unit.label,
      'expires_at', v_expires,
      'pricing_mode', coalesce(v_order.pricing_mode, 'driver'),
      'price', case when coalesce(v_order.pricing_mode, 'driver') = 'org'
                    then v_order.offered_price else null end,
      'workshop_name', (select p.workshop_name from public.providers p where p.id = v_order.provider_id)
    )
  );

  return v_offer;
end;
$function$;

revoke all on function public.create_manual_order_offer(uuid, uuid)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------------
-- 5) الإسناد من المدير: نسخة v2
--    فردي  → ربط مباشر (لا حلقة عروض؛ المدير هو السواق).
--    شركة  → عرض يدوي 2 دقيقة على الوحدة المختارة (السواق يقبل/يرفض).
-- ---------------------------------------------------------------------------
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
  v_order    public.orders%rowtype;
  v_unit     public.provider_units%rowtype;
  v_org_type text;
  v_row      public.orders%rowtype;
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
  if v_order.status not in ('pending'::public.order_status) then
    raise exception 'ORDER_NOT_ASSIGNABLE';
  end if;
  if v_order.unit_id is not null and v_order.unit_id <> p_unit_id then
    raise exception 'ORDER_TAKEN';
  end if;

  select coalesce(org_type, 'individual') into v_org_type
    from public.providers where id = auth.uid();

  -- الفردي: نفس السلوك القديم — ربط مباشر للوحدة الوحيدة.
  if v_org_type = 'individual' then
    select * into v_unit from public.provider_units
     where id = p_unit_id and provider_id = auth.uid();
    if v_unit.id is null then raise exception 'UNIT_NOT_FOUND'; end if;
    if v_unit.status <> 'active' then raise exception 'UNIT_NOT_ACTIVE'; end if;
    if not public.order_offer_unit_is_free(v_unit.id, p_order_id) then
      raise exception 'UNIT_BUSY';
    end if;

    update public.orders
       set unit_id = p_unit_id, updated_at = now()
     where id = p_order_id
       and unit_id is null
       and status = 'pending'::public.order_status
    returning * into v_row;

    if v_row.id is null then raise exception 'ORDER_TAKEN'; end if;

    -- نفس حماية 20261203050049 الحية: لا صف new_order ثانٍ لنفس السواق
    -- على نفس الطلب (البث عند الإنشاء أو إسناد سابق أنشأه بالفعل).
    if v_unit.driver_id is not null and v_unit.driver_id <> auth.uid() then
      insert into public.notifications (user_id, order_id, type, metadata)
      select v_unit.driver_id, p_order_id, 'new_order',
             jsonb_build_object(
               'service_type_id', v_row.service_type_id,
               'service_name', (select st.name_ar from public.service_types st where st.id = v_row.service_type_id)
             )
       where not exists (
         select 1 from public.notifications n
          where n.user_id = v_unit.driver_id
            and n.order_id = p_order_id
            and n.type = 'new_order'
       );
    end if;

    return v_row;
  end if;

  -- الشركة: عرض يدوي على السواق (قبول/رفض خلال دقيقتين).
  perform public.create_manual_order_offer(p_order_id, p_unit_id);

  select * into v_row from public.orders where id = p_order_id;
  return v_row;
end;
$function$;

revoke all on function public.assign_order_to_unit(uuid, uuid) from public, anon;
grant execute on function public.assign_order_to_unit(uuid, uuid) to authenticated;


-- ---------------------------------------------------------------------------
-- 6) قبول السواق للعرض
--    driver mode → السعر/الوقت من السواق في نفس النداء.
--    org mode    → السعر/الوقت من المدير مسبقاً؛ أي سعر يرسله السواق يُرفض.
-- ---------------------------------------------------------------------------
create or replace function public.accept_order_offer(
  p_offer_id    uuid,
  p_price       numeric default null,
  p_eta_minutes integer default null,
  p_notes       text    default null,
  p_attachments text[]  default null
)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_offer    public.order_offers%rowtype;
  v_order    public.orders%rowtype;
  v_unit     public.provider_units%rowtype;
  v_owner    uuid;
  v_service  text;
  v_price    numeric;
  v_row      public.orders%rowtype;
  v_url      text;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_offer from public.order_offers where id = p_offer_id;
  if v_offer.id is null then
    raise exception 'OFFER_NOT_FOUND';
  end if;
  if v_offer.driver_id is distinct from auth.uid() then
    raise exception 'NOT_OFFER_DRIVER';
  end if;

  -- ترتيب الأقفال الموحّد: الطلب → الوحدة → العرض (نفس ترتيب الرفض/الإسناد).
  select * into v_order from public.orders where id = v_offer.order_id for update;
  if v_order.id is null then
    raise exception 'OFFER_NOT_FOUND';
  end if;

  select * into v_unit from public.provider_units where id = v_offer.unit_id for update;

  select * into v_offer from public.order_offers where id = p_offer_id for update;

  if v_offer.status <> 'offered' then
    raise exception 'OFFER_NOT_OPEN';
  end if;
  if v_offer.expires_at <= now() then
    -- لا نُغلق/نُقدّم داخل هذا الاستدعاء: أي exception يُلغي ما كتبناه.
    -- الـcron (كل دقيقة) يغلقه ويقدّم العرض التالي.
    raise exception 'OFFER_EXPIRED';
  end if;

  if v_order.status <> 'pending'::public.order_status or v_order.unit_id is not null then
    raise exception 'OFFER_NOT_OPEN';
  end if;
  if v_unit.status <> 'active' or not v_unit.is_online or v_unit.driver_id is distinct from auth.uid() then
    raise exception 'UNIT_NOT_AVAILABLE';
  end if;
  if not public.order_offer_unit_is_free(v_unit.id, v_order.id) then
    raise exception 'UNIT_BUSY';
  end if;

  v_owner   := v_order.car_owner_id;
  v_service := v_order.service_type_id;

  if coalesce(v_order.pricing_mode, 'driver') = 'org' then
    -- المدير هو من يحدد السعر؛ لا يُقبل سعر من السواق.
    if p_price is not null then
      raise exception 'PRICE_FIXED_BY_ORG';
    end if;
    if v_order.offered_price is null or v_order.offered_price <= 0 then
      raise exception 'ORDER_NOT_PRICED';
    end if;
    v_price := v_order.offered_price;
  else
    if p_price is null or p_price <= 0 then
      raise exception 'INVALID_PRICE';
    end if;
    v_price := p_price;

    if coalesce(array_length(p_attachments, 1), 0) > 10 then
      raise exception 'TOO_MANY_ATTACHMENTS';
    end if;
    if p_attachments is not null then
      foreach v_url in array p_attachments loop
        if not public.is_valid_order_attachment(v_url, v_owner) then
          raise exception 'INVALID_ATTACHMENT_URL';
        end if;
      end loop;
    end if;
  end if;

  -- العرض يُقبل قبل تحديث الطلب: تريجر إغلاق الطلب يلغي العروض «offered»
  -- فقط، فلا يمسّ هذا الصف بعد قبوله.
  update public.order_offers
     set status = 'accepted', responded_at = now()
   where id = p_offer_id and status = 'offered';

  update public.orders
     set status = 'priced'::public.order_status,
         unit_id = v_unit.id,
         offered_price = v_price,
         provider_notes = case when coalesce(v_order.pricing_mode, 'driver') = 'org'
                               then v_order.provider_notes else p_notes end,
         eta_minutes = case when coalesce(v_order.pricing_mode, 'driver') = 'org'
                            then v_order.eta_minutes else p_eta_minutes end,
         provider_attachments = case when coalesce(v_order.pricing_mode, 'driver') = 'org'
                                     then v_order.provider_attachments else p_attachments end,
         updated_at = now()
   where id = v_order.id
     and status = 'pending'::public.order_status
     and unit_id is null
  returning * into v_row;

  if v_row.id is null then
    raise exception 'OFFER_NOT_OPEN';
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    v_order.id,
    'price_offer',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select st.name_ar from public.service_types st where st.id = v_service),
      'price', v_price,
      'provider_notes', v_row.provider_notes,
      'eta_minutes', v_row.eta_minutes,
      'attachments', coalesce(v_row.provider_attachments, '{}'),
      'unit_label', v_unit.label
    )
  );

  return v_row;
end;
$function$;

revoke all on function public.accept_order_offer(uuid, numeric, integer, text, text[])
  from public, anon;
grant execute on function public.accept_order_offer(uuid, numeric, integer, text, text[])
  to authenticated;


-- ---------------------------------------------------------------------------
-- 7) رفض السواق للعرض
--    auto   → تلقائياً للوحدة التالية، وإلا إشعار «استُنفدت الوحدات» للمدير.
--    manual → إشعار للمدير بالرافض مع خيارَي إعادة الإسناد/الرفض.
-- ---------------------------------------------------------------------------
create or replace function public.reject_order_offer(
  p_offer_id uuid,
  p_reason   text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_offer  public.order_offers%rowtype;
  v_order  public.orders%rowtype;
  v_unit   public.provider_units%rowtype;
  v_next   uuid;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_offer from public.order_offers where id = p_offer_id;
  if v_offer.id is null then
    raise exception 'OFFER_NOT_FOUND';
  end if;
  if v_offer.driver_id is distinct from auth.uid() then
    raise exception 'NOT_OFFER_DRIVER';
  end if;

  select * into v_order from public.orders where id = v_offer.order_id for update;
  if v_order.id is null then
    raise exception 'OFFER_NOT_FOUND';
  end if;

  select * into v_unit from public.provider_units where id = v_offer.unit_id for update;

  select * into v_offer from public.order_offers where id = p_offer_id for update;
  if v_offer.status <> 'offered' then
    raise exception 'OFFER_NOT_OPEN';
  end if;

  if v_offer.expires_at <= now() then
    -- أي exception هنا يُلغي أي كتابة، لذا نكتفي بالإشارة؛ الـcron يغلقه ويقدّم التالي.
    raise exception 'OFFER_EXPIRED';
  end if;

  update public.order_offers
     set status = 'rejected',
         responded_at = now(),
         reject_reason = nullif(btrim(p_reason), '')
   where id = p_offer_id and status = 'offered';

  if v_order.status <> 'pending'::public.order_status then
    return jsonb_build_object('status', 'rejected', 'next_offer_id', null, 'exhausted', true);
  end if;

  if v_offer.source = 'auto' then
    v_next := public.offer_order_to_next_unit(v_order.id);
    return jsonb_build_object(
      'status', 'rejected',
      'next_offer_id', v_next,
      'exhausted', v_next is null
    );
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_order.provider_id,
    v_order.id,
    'offer_rejected',
    public.order_offer_unit_summary(v_unit.id)
      || jsonb_build_object(
           'service_type_id', v_order.service_type_id,
           'service_name', (select st.name_ar from public.service_types st where st.id = v_order.service_type_id),
           'reason', nullif(btrim(p_reason), '')
         )
  );

  return jsonb_build_object('status', 'rejected', 'next_offer_id', null, 'exhausted', false);
end;
$function$;

revoke all on function public.reject_order_offer(uuid, text) from public, anon;
grant execute on function public.reject_order_offer(uuid, text) to authenticated;


-- ---------------------------------------------------------------------------
-- 8) انتهاء العروض — كل دقيقة (cron)
-- ---------------------------------------------------------------------------
create or replace function public.expire_order_offers()
returns integer
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_offer   public.order_offers%rowtype;
  v_order   public.orders%rowtype;
  v_unit    public.provider_units%rowtype;
  v_won     uuid;
  v_count   integer := 0;
begin
  for v_offer in
    select * from public.order_offers
     where status = 'offered'
       and expires_at <= now()
     order by expires_at
     limit 200
  loop
    select * into v_order from public.orders where id = v_offer.order_id for update;
    if v_order.id is null or v_order.status <> 'pending'::public.order_status then
      update public.order_offers
         set status = 'cancelled', responded_at = now()
       where id = v_offer.id and status = 'offered';
      continue;
    end if;

    update public.order_offers
       set status = 'expired', responded_at = now()
     where id = v_offer.id and status = 'offered'
    returning id into v_won;

    if v_won is null then
      continue; -- سبقنا القبول/الرفض
    end if;
    v_count := v_count + 1;

    if v_offer.source = 'auto' then
      perform public.offer_order_to_next_unit(v_offer.order_id);
    else
      select * into v_unit from public.provider_units where id = v_offer.unit_id;
      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        v_order.provider_id,
        v_order.id,
        'offer_expired',
        coalesce(public.order_offer_unit_summary(v_offer.unit_id), '{}'::jsonb)
          || jsonb_build_object(
               'service_type_id', v_order.service_type_id,
               'service_name', (select st.name_ar from public.service_types st where st.id = v_order.service_type_id)
             )
      );
    end if;
  end loop;

  return v_count;
end;
$function$;

revoke all on function public.expire_order_offers() from public, anon, authenticated;

do $$
begin
  perform cron.unschedule('expire-order-offers');
exception when others then
  null;
end $$;

select cron.schedule(
  'expire-order-offers',
  '* * * * *',
  'select public.expire_order_offers();'
);

comment on function public.expire_order_offers() is
  'Cron every minute: expires open order offers. Auto offers cascade to the next unit; manual ones notify the manager.';


-- ---------------------------------------------------------------------------
-- 9) provider_set_price — نسخة v3
--    org + شركة    : المدير يسعّر ويترك الحالة pending ثم يبدأ العرض (auto).
--    driver + فردي : المسار القديم حرفياً (سعر + ربط الوحدة + إشعار المالك).
--    driver + شركة : لا تسعير مباشر — السعر يأتي مع قبول العرض.
-- ---------------------------------------------------------------------------
create or replace function public.provider_set_price(
  p_order_id    uuid,
  p_price       numeric,
  p_notes       text   default null,
  p_eta_minutes integer default null,
  p_attachments text[] default null
)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_provider uuid;
  v_owner    uuid;
  v_service  text;
  v_status   public.order_status;
  v_pricing  text;
  v_dispatch text;
  v_assigned uuid;
  v_org_type text;
  v_row      public.orders;
  v_url      text;
  v_unit     uuid;
begin
  if auth.uid() is null then
    raise exception 'NOT_PROVIDER';
  end if;

  select provider_id, car_owner_id, service_type_id, status,
         coalesce(pricing_mode, 'driver'), unit_id,
         case when dispatch_mode = 'manual' then 'manual' else 'auto' end
    into v_provider, v_owner, v_service, v_status, v_pricing, v_assigned, v_dispatch
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;
  if v_status <> 'pending'::public.order_status then
    raise exception 'ORDER_NOT_PENDING';
  end if;

  select coalesce(org_type, 'individual') into v_org_type
    from public.providers where id = v_provider;

  if p_price is null or p_price <= 0 then
    raise exception 'INVALID_PRICE';
  end if;

  if coalesce(array_length(p_attachments, 1), 0) > 10 then
    raise exception 'TOO_MANY_ATTACHMENTS';
  end if;
  if p_attachments is not null then
    foreach v_url in array p_attachments loop
      if not public.is_valid_order_attachment(v_url, v_owner) then
        raise exception 'INVALID_ATTACHMENT_URL';
      end if;
    end loop;
  end if;

  -- ── سعر المدير (org) — شركة فقط ──────────────────────────────────────────
  if v_pricing = 'org' and v_org_type <> 'individual' then
    if auth.uid() <> v_provider then
      raise exception 'NOT_PROVIDER';
    end if;

    update public.orders
       set offered_price = p_price,
           provider_notes = p_notes,
           eta_minutes = p_eta_minutes,
           provider_attachments = p_attachments,
           updated_at = now()
     where id = p_order_id
       and status = 'pending'::public.order_status
       and unit_id is null
    returning * into v_row;

    if v_row.id is null then
      raise exception 'ORDER_TAKEN';
    end if;

    -- العرض بدأ بالفعل → تحديث السعر لا يعيد التوزيع من أوله.
    if v_dispatch = 'auto'
       and not exists (
         select 1 from public.order_offers
          where order_id = p_order_id and status = 'offered'
       ) then
      perform public.offer_order_to_next_unit(p_order_id);
    end if;

    return v_row;
  end if;

  -- ── سعر السواق (driver) — أو الفردي بكل أوضاعه ─────────────────────────
  if v_pricing = 'org' and v_org_type = 'individual' then
    if auth.uid() <> v_provider then
      raise exception 'NOT_PROVIDER';
    end if;
    select u.id into v_unit
      from public.provider_units u
     where u.provider_id = v_provider and u.status = 'active'
     order by u.created_at limit 1;
  else
    select u.id into v_unit
      from public.provider_units u
     where u.provider_id = v_provider
       and u.status = 'active'
       and u.driver_id = auth.uid()
       and u.is_online
     order by u.created_at
     limit 1;

    if v_unit is null then
      if v_org_type = 'individual' and auth.uid() = v_provider then
        select u.id into v_unit
          from public.provider_units u
         where u.provider_id = v_provider and u.status = 'active'
         order by u.created_at limit 1;
      else
        -- شركة في وضع driver: السعر يأتي مع قبول العرض، لا عبر هذه الدالة.
        raise exception 'OFFER_REQUIRED';
      end if;
    end if;
  end if;

  if v_unit is null then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_assigned is not null and v_assigned <> v_unit then
    raise exception 'ORDER_TAKEN';
  end if;
  if not public.order_offer_unit_is_free(v_unit, p_order_id) then
    raise exception 'PROVIDER_BUSY';
  end if;

  update public.orders
     set status = 'priced'::public.order_status,
         unit_id = v_unit,
         offered_price = p_price,
         provider_notes = p_notes,
         eta_minutes = p_eta_minutes,
         provider_attachments = p_attachments,
         updated_at = now()
   where id = p_order_id
     and status = 'pending'::public.order_status
     and unit_id is null
  returning * into v_row;

  if v_row.id is null then
    raise exception 'ORDER_TAKEN';
  end if;

  -- أي عرض مفتوح على هذا الطلب انتهى دوره بهذا التسعير.
  update public.order_offers
     set status = 'cancelled', responded_at = now(), reject_reason = 'priced_by_provider'
   where order_id = p_order_id and status = 'offered';

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'price_offer',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service),
      'price', p_price,
      'provider_notes', p_notes,
      'eta_minutes', p_eta_minutes,
      'attachments', coalesce(p_attachments, '{}')
    )
  );

  return v_row;
end;
$function$;

revoke all on function public.provider_set_price(uuid, numeric, text, integer, text[])
  from public, anon;
grant execute on function public.provider_set_price(uuid, numeric, text, integer, text[])
  to authenticated;


-- ---------------------------------------------------------------------------
-- 10) provider_reject_order — نسخة v2
--     المدير يرفض طلباً لم يحصل على سواق: يُغلق أي عرض مفتوح ويُخطر المالك.
-- ---------------------------------------------------------------------------
create or replace function public.provider_reject_order(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_provider uuid;
  v_owner    uuid;
  v_service  text;
  v_status   public.order_status;
  v_row      public.orders;
begin
  select provider_id, car_owner_id, service_type_id, status
    into v_provider, v_owner, v_service, v_status
  from public.orders where id = p_order_id for update;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;
  if v_provider <> auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_status <> 'pending'::public.order_status then
    raise exception 'ORDER_NOT_PENDING';
  end if;

  update public.order_offers
     set status = 'cancelled', responded_at = now(), reject_reason = 'provider_declined'
   where order_id = p_order_id and status = 'offered';

  update public.orders
     set status = 'rejected_by_provider'::public.order_status, updated_at = now()
   where id = p_order_id
  returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'order_rejected',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service),
      'by', 'provider'
    )
  );

  return v_row;
end;
$function$;

revoke all on function public.provider_reject_order(uuid) from public, anon;
grant execute on function public.provider_reject_order(uuid) to authenticated;


-- ---------------------------------------------------------------------------
-- 11) create_order_for_provider — نسخة v2
--     * فحص الانشغال على مستوى الوحدة (priced أو confirmed)، ووحدة أونلاين
--       ومخصصة للخدمة فعلاً — لا مجرد وجود وحدة في المؤسسة.
--     * التوجيه حسب اللقطة: فردي/يدوي/auto+org → إشعار للمزوّد (المدير).
--       auto+driver → يبدأ العرض التلقائي فوراً.
-- ---------------------------------------------------------------------------
create or replace function public.create_order_for_provider(
  p_provider_id      uuid,
  p_service_type_id  text,
  p_vehicle_id       uuid,
  p_latitude         double precision,
  p_longitude        double precision,
  p_notes            text,
  p_auto_cancel      boolean,
  p_address_text     text   default null,
  p_currency         text   default 'EGP',
  p_attachments      text[] default null
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_owner      uuid := auth.uid();
  v_id         uuid;
  v_url        text;
  v_brand_id   text;
  v_brand_name text;
  v_model_name text;
  v_trim_id    text;
  v_trim_name  text;
  v_color_id   text;
  v_color_name text;
  v_year       integer;
  v_plate      text;
  v_dispatch   text;
  v_pricing    text;
  v_org_type   text;
  v_has_free   boolean;
  v_service    text;
begin
  if v_owner is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not public.get_my_phone_verified() then
    raise exception 'PHONE_NOT_VERIFIED';
  end if;

  -- سقف طلبين نشطين، مع قفل ذرّي على هوية العميل ضد النقر المزدوج.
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

  if p_provider_id is null or p_provider_id = v_owner then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;
  if not exists (select 1 from public.providers pr where pr.id = p_provider_id) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;
  if not public.is_provider_eligible_for_order(
           p_provider_id, p_service_type_id, p_latitude, p_longitude
         ) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;

  -- وحدة قابلة للاستلام فعلاً: نشطة + أونلاين + عليها سواق + تخصص يطابق
  -- الخدمة + بلا طلب priced/confirmed.
  select exists (
    select 1
      from public.provider_units u
     where u.provider_id = p_provider_id
       and u.status = 'active'
       and u.is_online
       and u.driver_id is not null
       and exists (
             select 1 from public.profiles pf
              where pf.id = u.driver_id and pf.frozen_at is null
           )
       and exists (
             select 1 from public.provider_unit_specializations us
              where us.unit_id = u.id
                and us.service_type_id = p_service_type_id
           )
       and public.order_offer_unit_is_free(u.id, null)
  ) into v_has_free;
  if not coalesce(v_has_free, false) then
    raise exception 'PROVIDER_BUSY';
  end if;

  select case when dispatch_mode = 'manual' then 'manual' else 'auto' end,
         coalesce(pricing_mode, 'driver'),
         coalesce(org_type, 'individual')
    into v_dispatch, v_pricing, v_org_type
  from public.providers
  where id = p_provider_id;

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
  where v.id = p_vehicle_id and v.user_id = v_owner;

  if not found then
    raise exception 'VEHICLE_NOT_FOUND';
  end if;

  if coalesce(array_length(p_attachments, 1), 0) > 10 then
    raise exception 'TOO_MANY_ATTACHMENTS';
  end if;
  if p_attachments is not null then
    foreach v_url in array p_attachments loop
      if not public.is_valid_order_attachment(v_url, v_owner) then
        raise exception 'INVALID_ATTACHMENT_URL';
      end if;
    end loop;
  end if;

  insert into public.orders (
    car_owner_id, provider_id, service_type_id, status,
    car_make, car_model, car_year,
    vehicle_id, car_brand_id, car_trim_id, car_trim,
    car_color_id, car_color, car_plate,
    latitude, longitude, address_text, notes,
    owner_phone, currency, auto_cancel, share_phone, attachments,
    dispatch_mode, pricing_mode
  )
  values (
    v_owner, p_provider_id, p_service_type_id, 'pending',
    v_brand_name, v_model_name, v_year,
    p_vehicle_id, v_brand_id, v_trim_id, v_trim_name,
    v_color_id, v_color_name, v_plate,
    p_latitude, p_longitude, p_address_text, p_notes,
    null, coalesce(p_currency, 'EGP'), p_auto_cancel, false, p_attachments,
    v_dispatch, v_pricing
  )
  returning id into v_id;

  if p_auto_cancel then
    update public.orders
       set respond_deadline = now() + interval '5 minutes'
     where id = v_id;
  end if;

  select st.name_ar into v_service
    from public.service_types st where st.id = p_service_type_id;

  -- auto + driver + شركة: التوزيع يبدأ الآن.
  if v_org_type = 'company' and v_dispatch = 'auto' and v_pricing = 'driver' then
    perform public.offer_order_to_next_unit(v_id);
    return v_id;
  end if;

  -- فردي / يدوي / auto+org: الطلب يصل للمزوّد (المدير أو السواق نفسه).
  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    p_provider_id, v_id, 'new_order',
    jsonb_build_object(
      'service_type_id', p_service_type_id,
      'service_name', v_service
    )
  );

  return v_id;
end;
$function$;

revoke all on function public.create_order_for_provider(uuid, text, uuid, double precision, double precision, text, boolean, text, text, text[])
  from public, anon;
grant execute on function public.create_order_for_provider(uuid, text, uuid, double precision, double precision, text, boolean, text, text, text[])
  to authenticated;


-- ---------------------------------------------------------------------------
-- 12) owner_accept_price — نسخة v2
--     ثابت جديد: لا تأكيد لطلب شركة قبل ربطه بوحدة.
-- ---------------------------------------------------------------------------
create or replace function public.owner_accept_price(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_provider  uuid;
  v_service   text;
  v_unit      uuid;
  v_org_type  text;
  v_row       public.orders;
  v_needs_ack boolean;
  v_ack_at    timestamptz;
  v_recipient uuid;
begin
  select provider_id, service_type_id, unit_id, owner_offer_consent_at,
         (coalesce(btrim(provider_notes), '') <> ''
          or coalesce(array_length(provider_attachments, 1), 0) > 0)
    into v_provider, v_service, v_unit, v_ack_at, v_needs_ack
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;

  -- إقرار صريح بكلام المزوّد قبل الالتزام بالسعر.
  if v_needs_ack and v_ack_at is null then
    raise exception 'OFFER_NOT_ACKNOWLEDGED: acknowledge the provider notes before accepting';
  end if;

  select coalesce(org_type, 'individual') into v_org_type
    from public.providers where id = v_provider;

  if v_org_type = 'company' and v_unit is null then
    raise exception 'UNIT_NOT_ASSIGNED';
  end if;

  if v_unit is not null then
    if exists (
      select 1 from public.orders o
       where o.unit_id = v_unit
         and o.status = 'confirmed'::public.order_status
         and o.id <> p_order_id
    ) then
      raise exception 'PROVIDER_BUSY';
    end if;
  else
    if exists (
      select 1 from public.orders o
       where o.provider_id = v_provider
         and o.status = 'confirmed'::public.order_status
         and o.id <> p_order_id
    ) then
      raise exception 'PROVIDER_BUSY';
    end if;
  end if;

  begin
    update public.orders
    set status = 'confirmed', updated_at = now()
    where id = p_order_id and status = 'priced' and car_owner_id = auth.uid()
    returning * into v_row;
  exception when unique_violation then
    -- خسر سباق التأكيد: وحدة أخرى تأكدت أولاً.
    raise exception 'PROVIDER_BUSY';
  end;

  if v_row.id is null then
    raise exception 'NOT_PRICED_OR_NOT_OWNER';
  end if;

  select coalesce(
           (select u.driver_id from public.provider_units u where u.id = v_row.unit_id),
           v_provider
         )
    into v_recipient;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_recipient,
    p_order_id,
    'order_confirmed',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service)
    )
  );

  return v_row;
end;
$$;

revoke all on function public.owner_accept_price(uuid) from public, anon;
grant execute on function public.owner_accept_price(uuid) to authenticated;


-- ---------------------------------------------------------------------------
-- 13) قراءات السواق (RLS على orders لا تشمله؛ نمر عبر RPC مُقنَّن)
-- ---------------------------------------------------------------------------

-- العروض المفتوحة للسواق الحالي — بلا هاتف المالك وبلا أي بيانات حساسة.
create or replace function public.get_my_order_offers()
returns jsonb
language sql
stable
security definer
set search_path to ''
as $function$
  select coalesce(
    jsonb_agg(
      jsonb_build_object(
        'offer_id', oo.id,
        'order_id', oo.order_id,
        'expires_at', oo.expires_at,
        'created_at', oo.created_at,
        'source', oo.source,
        'unit_id', oo.unit_id,
        'unit_label', u.label,
        'service_type_id', o.service_type_id,
        'service_name', (select st.name_ar from public.service_types st where st.id = o.service_type_id),
        'address_text', o.address_text,
        'latitude', o.latitude,
        'longitude', o.longitude,
        'notes', o.notes,
        'attachments', coalesce(o.attachments, '{}'),
        'car_make', o.car_make,
        'car_model', o.car_model,
        'car_year', o.car_year,
        'car_color', o.car_color,
        'car_plate', o.car_plate,
        'pricing_mode', coalesce(o.pricing_mode, 'driver'),
        'price', case when coalesce(o.pricing_mode, 'driver') = 'org' then o.offered_price else null end,
        'eta_minutes', case when coalesce(o.pricing_mode, 'driver') = 'org' then o.eta_minutes else null end,
        'provider_notes', case when coalesce(o.pricing_mode, 'driver') = 'org' then o.provider_notes else null end,
        'workshop_name', (select p.workshop_name from public.providers p where p.id = o.provider_id)
      )
      order by oo.created_at desc
    ),
    '[]'::jsonb
  )
  from public.order_offers oo
  join public.orders o on o.id = oo.order_id
  join public.provider_units u on u.id = oo.unit_id
  where oo.driver_id = auth.uid()
    and oo.status = 'offered'
    and oo.expires_at > now();
$function$;

revoke all on function public.get_my_order_offers() from public, anon;
grant execute on function public.get_my_order_offers() to authenticated;

-- مُشكّل مشترك لصف الطلب كما يراه السواق (لا يحوي هاتف المالك إطلاقاً).
-- يُنشأ قبل get_my_driver_orders لأن Postgres يتحقق من جسم الدالة عند الإنشاء.
create or replace function public.order_json_for_driver(o public.orders)
returns jsonb
language sql
stable
security definer
set search_path to ''
as $function$
  select jsonb_build_object(
    'order_id', o.id,
    'status', o.status,
    'service_type_id', o.service_type_id,
    'service_name', (select st.name_ar from public.service_types st where st.id = o.service_type_id),
    'address_text', o.address_text,
    'latitude', o.latitude,
    'longitude', o.longitude,
    'notes', o.notes,
    'attachments', coalesce(o.attachments, '{}'),
    'car_make', o.car_make,
    'car_model', o.car_model,
    'car_year', o.car_year,
    'car_color', o.car_color,
    'car_plate', o.car_plate,
    'price', o.offered_price,
    'provider_notes', o.provider_notes,
    'eta_minutes', o.eta_minutes,
    'provider_attachments', coalesce(o.provider_attachments, '{}'),
    'created_at', o.created_at,
    'updated_at', o.updated_at,
    'can_contact', o.status in ('confirmed'::public.order_status,
                                'awaiting_completion'::public.order_status)
  );
$function$;

revoke all on function public.order_json_for_driver(public.orders)
  from public, anon, authenticated;

-- طلبات السواق: النشطة على وحدته + آخر المنتهية (بلا هاتف المالك).
create or replace function public.get_my_driver_orders()
returns jsonb
language sql
stable
security definer
set search_path to ''
as $function$
  select jsonb_build_object(
    'active', coalesce(
      (
        select jsonb_agg(public.order_json_for_driver(o) order by o.updated_at desc)
          from public.orders o
          join public.provider_units u on u.id = o.unit_id
         where u.driver_id = auth.uid()
           and u.status = 'active'
           and o.status in ('priced'::public.order_status,
                            'confirmed'::public.order_status,
                            'awaiting_completion'::public.order_status)
      ),
      '[]'::jsonb
    ),
    'recent', coalesce(
      (
        select jsonb_agg(x.j order by x.updated_at desc)
          from (
            select public.order_json_for_driver(o) as j, o.updated_at
              from public.orders o
              join public.provider_units u on u.id = o.unit_id
             where u.driver_id = auth.uid()
               and u.status = 'active'
               and o.status in ('completed'::public.order_status,
                                'cancelled'::public.order_status)
             order by o.updated_at desc
             limit 20
          ) x
      ),
      '[]'::jsonb
    )
  );
$function$;

revoke all on function public.get_my_driver_orders() from public, anon;
grant execute on function public.get_my_driver_orders() to authenticated;


-- =============================================================================
-- دعم دور السواق في المسار القائم: كتابة الموقع والإتمام.
-- الدالتان كانتا تقبلان provider_id فقط؛ المؤسسة provider_id هو المؤسسة نفسها،
-- فالسواق كان يُرفض. نوسّع الصلاحية إلى سائق الوحدة المرتبطة بالطلب (وحدها).
-- التوقيع كما هو؛ نستبدل الجسم فقط.
create or replace function public.update_provider_order_location(
  p_order_id   uuid,
  p_lat        double precision,
  p_lng        double precision,
  p_accuracy   double precision default null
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

  -- مزوّد فردي: provider_id. مؤسسة: سائق الوحدة المعيَّنة، أو المدير نفسه.
  if not exists (
    select 1
      from public.orders o
     where o.id = p_order_id
       and (
         o.provider_id = v_uid
         or (
           o.unit_id is not null
           and exists (
             select 1 from public.provider_units u
              where u.id = o.unit_id
                and u.driver_id = v_uid
                and u.status = 'active'
           )
         )
       )
  ) then
    raise exception 'NOT_ASSIGNED';
  end if;

  select o.status into v_status from public.orders o where o.id = p_order_id;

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

revoke all on function public.update_provider_order_location(uuid, double precision, double precision, double precision) from public, anon;
grant execute on function public.update_provider_order_location(uuid, double precision, double precision, double precision) to authenticated;

-- الإتمام: نفس المنطق والرسائل، مع قبول سائق الوحدة كطرف مصرَّح.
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
    select 1
      from public.orders o
     where o.id = p_order_id
       and o.status = 'confirmed'
       and (
         o.provider_id = auth.uid()
         or (
           o.unit_id is not null
           and exists (
             select 1 from public.provider_units u
              where u.id = o.unit_id
                and u.driver_id = auth.uid()
                and u.status = 'active'
           )
         )
       )
  ) then
    raise exception 'NOT_CONFIRMED_OR_NOT_PROVIDER';
  end if;

  if exists (
    select 1 from public.order_price_revisions
    where order_id = p_order_id and status = 'pending'
  ) then
    raise exception 'PRICE_REVISION_PENDING';
  end if;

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
  set status = 'awaiting_completion',
      completion_requested_at = now(),
      completion_reminders_sent = 0,
      completion_last_reminder_at = null,
      updated_at = now()
  where id = p_order_id
  returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'order_completion_request',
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
-- التحقق بعد التطبيق (يُشغَّل في SQL Editor ويُعاد يدوياً)
-- =============================================================================
-- 1) الدوال الجديدة موجودة؟
-- select proname from pg_proc
--  where pronamespace = 'public'::regnamespace
--    and proname in ('offer_order_to_next_unit','create_manual_order_offer',
--                    'accept_order_offer','reject_order_offer','expire_order_offers',
--                    'get_my_order_offers','get_my_driver_orders')
--  order by proname;
--
-- 2) الجدولة الدقيقة:
-- select jobname, schedule, command from cron.job where jobname = 'expire-order-offers';
--
-- 3) التريجرات:
-- select tgname, tgrelid::regclass from pg_trigger
--  where tgname in ('trg_cancel_order_offers_on_close','trg_cancel_unit_offers_when_unavailable')
--    and not tgisinternal;
--
-- 4) قيم التوزيع بعد التطبيع:
-- select dispatch_mode, count(*) from public.providers group by 1;
--
-- 5) طلب حقيقي للتجربة (بعد نشر send-offer-sms):
-- select oo.*, o.status, o.unit_id, o.offered_price
--   from public.order_offers oo join public.orders o on o.id = oo.order_id
--  order by oo.created_at desc limit 10;
