-- =============================================================================
-- وضع العمل وسيارة الخدمة وجاهزية حساب المزوّد
--
-- الهدف:
--   1) المزوّد الفردي يعلن وضعه: عربية ملك / استعارة أو تأجير / ورشة بدون عربية.
--   2) الظهور للعملاء يُحسب من الوحدات القابلة للتشغيل، لا من حساب المزوّد فقط:
--      وحدة نشطة + سواق + تخصص يغطي الخدمة (+ عربية مسجّلة للشركة وعربية الملك).
--   3) حساب شركة بلا وحدات لا يعلَن «أونلاين» أبداً.
--   4) get_my_org يعيد جاهزية الحساب ونواقصه ليعرضها التطبيق للمزوّد.
--
-- لا تغيير على أي بيانات عميل/طلب. لا تغيير على سياسات RLS.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1) عمود وضع العمل (للفردي فقط؛ الشركة وضعها = وحداتها)
-- ---------------------------------------------------------------------------
alter table public.providers
  add column if not exists work_mode text;

alter table public.providers drop constraint if exists providers_work_mode_check;
alter table public.providers add constraint providers_work_mode_check
  check (work_mode is null or work_mode in ('own_vehicle', 'rental', 'workshop_only'));

comment on column public.providers.work_mode is
  'للمزوّد الفردي: own_vehicle = عربية خدمة ملكه، rental = يستعير/يستأجر حسب الطلب، '
  'workshop_only = ورشة/معدات بدون عربية خدمة (خدمة موقعية فقط). '
  'null = حساب قديم لم يعلن وضعه بعد (يظل مرئياً كما هو حتى يعلن).';

-- فردي كان يعلن has_vehicle=true: وضعه الفعلي = عربية ملك. لا نغيّر غيره.
update public.providers
   set work_mode = 'own_vehicle'
 where org_type = 'individual'
   and work_mode is null
   and has_vehicle = true;

-- ---------------------------------------------------------------------------
-- 2) ظهور الشركة = وحداتها: منع أي كتابة تعلن الشركة «أونلاين» بلا وحدات
-- ---------------------------------------------------------------------------
create or replace function public.enforce_company_presence_from_units()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.org_type = 'company' then
    new.is_online := exists (
      select 1
        from public.provider_units u
       where u.provider_id = new.id
         and u.status = 'active'
         and u.is_online
    );
    if new.is_online = false and old.is_online = true then
      new.logged_out_at := now();
    end if;
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_enforce_company_presence_from_units on public.providers;
create trigger trg_enforce_company_presence_from_units
  before update of is_online on public.providers
  for each row execute function public.enforce_company_presence_from_units();

-- وجود الشركة يُحسب من وحداتها. تُستدعى بعد أي تغيير يمسّ وحدة.
create or replace function public.refresh_provider_presence(p_provider_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit public.provider_units;
begin
  -- الفردي ظهوره من صف المزوّد نفسه؛ لا شيء نعيد حسابه.
  if not exists (
    select 1 from public.providers pr
     where pr.id = p_provider_id and pr.org_type = 'company'
  ) then
    return;
  end if;

  select * into v_unit
    from public.provider_units u
   where u.provider_id = p_provider_id
     and u.status = 'active'
     and u.is_online
   order by u.location_updated_at desc nulls last
   limit 1;

  update public.providers
     set is_online = (v_unit.id is not null),
         latitude = coalesce(v_unit.latitude, latitude),
         longitude = coalesce(v_unit.longitude, longitude),
         location_accuracy = coalesce(v_unit.location_accuracy, location_accuracy),
         location_updated_at = coalesce(v_unit.location_updated_at, location_updated_at),
         logged_out_at = case
           when v_unit.id is null then coalesce(logged_out_at, now())
           else null
         end
   where id = p_provider_id
     and org_type = 'company';
end;
$function$;

revoke all on function public.refresh_provider_presence(uuid) from public, anon, authenticated;

-- كل تغيير في توفّر وحدة أو سواقها يعيد حساب صف المؤسسة فوراً — يغطي
-- leave_org وحذف/إيقاف الوحدة دون الحاجة لمسّ كل RPC على حدة.
create or replace function public.sync_company_presence_from_units()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  perform public.refresh_provider_presence(coalesce(new.provider_id, old.provider_id));
  return null;
end;
$function$;

drop trigger if exists trg_sync_company_presence_from_units on public.provider_units;
create trigger trg_sync_company_presence_from_units
  after insert or update of status, is_online, driver_id or delete
  on public.provider_units
  for each row execute function public.sync_company_presence_from_units();

-- «الوحدة الواحدة تُقلّد صف المزوّد» سلوك فردي فقط. للشركة الاتجاه معاكس
-- (وحداتها هي الحقيقة)، وتركه يُنشئ حلقة trigger لا تنتهي مع refresh.
create or replace function public.mirror_single_unit_from_provider()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  update public.provider_units u
     set is_online          = new.is_online,
         latitude           = new.latitude,
         longitude          = new.longitude,
         location_accuracy  = new.location_accuracy,
         location_updated_at = new.location_updated_at,
         logged_out_at      = new.logged_out_at,
         updated_at         = now()
   where u.provider_id = new.id
     and coalesce(new.org_type, 'individual') <> 'company'
     and (select count(*) from public.provider_units u2 where u2.provider_id = new.id) = 1;
  return null;
end;
$function$;

-- إصلاح الصفوف الحالية: أي شركة معلنة أونلاين بلا وحدة أونلاين ترجع offline.
update public.providers
   set is_online = false
 where org_type = 'company'
   and is_online = true
   and not exists (
     select 1 from public.provider_units u
      where u.provider_id = providers.id
        and u.status = 'active'
        and u.is_online
   );

-- ---------------------------------------------------------------------------
-- 3) دالة الأهلية: الظهور من الوحدة القابلة للتشغيل، مع تغطية التخصص
-- ---------------------------------------------------------------------------
create or replace function public.is_provider_eligible_for_order(
  p_provider_id uuid,
  p_service_type_id text,
  p_owner_lat double precision,
  p_owner_lng double precision,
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
      and public.earth_distance(
            public.ll_to_earth(p_owner_lat, p_owner_lng),
            public.ll_to_earth(v.latitude, v.longitude)
          ) <= p_max_distance_meters
      and (
            pr.logged_out_at is null
            or now() - pr.logged_out_at < interval '2 hours'
          )
      -- الفردي لا يظهر قبل أن يعلن وضعه؛ الشركة وضعها = وحداتها.
      and (pr.org_type = 'company' or pr.work_mode is not null)
      -- وحدة قابلة للتشغيل فعلاً، وتغطي الخدمة المطلوبة، وبها عربية عند اللزوم.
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
      -- الحظر
      and not exists (
            select 1
              from public.user_blocks ub
             where ub.blocker_id = auth.uid()
               and ub.blocked_id = p_provider_id
          )
      -- التجميد
      and not exists (
            select 1
              from public.profiles pf
             where pf.id = p_provider_id
               and pf.frozen_at is not null
          )
  );
$function$;

-- ---------------------------------------------------------------------------
-- 4) العرض العام: has_vehicle يعكس الوحدات المجهزة + إضافة نوع الحساب/الوضع
-- ---------------------------------------------------------------------------
create or replace view public.public_provider_profiles as
 SELECT pr.id AS provider_id,
    pf.full_name,
    pf.phone_number,
    pr.workshop_name,
    pr.address,
    pr.latitude,
    pr.longitude,
    pr.support_scope,
    (
      coalesce(pr.has_vehicle, false)
      or (
        pr.org_type = 'company'
        and exists (
          select 1
            from public.provider_units u
           where u.provider_id = pr.id
             and u.status = 'active'
             and u.make is not null
             and u.model is not null
        )
      )
    ) AS has_vehicle,
    pr.vehicle_type,
    pr.vehicle_specs,
    pr.is_online,
    pr.created_at,
    COALESCE(rt.avg_rating, (0)::double precision) AS avg_rating,
    COALESCE(rt.rating_count, (0)::bigint) AS rating_count,
    COALESCE(ar.services, '{}'::text[]) AS services,
    pf.avatar_id,
    pf.avatar_url,
    pr.org_type,
    pr.work_mode
   FROM (((public.providers pr
     JOIN public.profiles pf ON ((pf.id = pr.id)))
     LEFT JOIN ( SELECT ratings.provider_id,
            (avg(ratings.rating))::double precision AS avg_rating,
            count(*) AS rating_count
           FROM public.ratings
          WHERE ratings.counted_in_average
            AND ratings.review_status = 'approved'
          GROUP BY ratings.provider_id) rt ON ((rt.provider_id = pr.id)))
     LEFT JOIN ( SELECT provider_specializations.provider_id,
            array_agg(provider_specializations.service_type_id ORDER BY provider_specializations.service_type_id) AS services
           FROM public.provider_specializations
          GROUP BY provider_specializations.provider_id) ar ON ((ar.provider_id = pr.id)));

grant select on public.public_provider_profiles to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 5) get_nearest_providers — work_mode للعميل + ترتيب مسافة ثم عربية مسجلة
-- ---------------------------------------------------------------------------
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
end;
$$;

comment on function public.get_nearest_providers(double precision, double precision, text, double precision) is
  'Nearby providers with an operable unit covering the requested service. Busy last, then distance, then registered vehicle first at equal distance. Never hides a provider just because demand exists.';

revoke all on function public.get_nearest_providers(double precision, double precision, text, double precision) from public, anon;
grant execute on function public.get_nearest_providers(double precision, double precision, text, double precision) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 6) get_provider_details — إضافة work_mode
-- ---------------------------------------------------------------------------
drop function if exists public.get_provider_details(uuid);

create or replace function public.get_provider_details(p_provider_id uuid)
returns table(
  provider_id uuid,
  full_name text,
  phone_number text,
  workshop_name text,
  address text,
  latitude double precision,
  longitude double precision,
  support_scope public.support_scope,
  has_vehicle boolean,
  vehicle_type text,
  vehicle_specs text,
  is_online boolean,
  is_busy boolean,
  avg_rating double precision,
  rating_count bigint,
  services text[],
  avatar_id text,
  avatar_url text,
  location_updated_at timestamptz,
  work_mode text
)
language plpgsql
security definer
set search_path to ''
as $$
begin
  return query
  select
    p.provider_id,
    p.full_name,
    p.phone_number,
    p.workshop_name,
    p.address,
    p.latitude,
    p.longitude,
    p.support_scope,
    p.has_vehicle,
    p.vehicle_type,
    p.vehicle_specs,
    p.is_online,
    exists (
      select 1 from public.orders o
       where o.provider_id = p.provider_id
         and o.status = 'confirmed'
    ) as is_busy,
    p.avg_rating,
    p.rating_count,
    p.services,
    p.avatar_id,
    p.avatar_url,
    (select pr.location_updated_at
       from public.providers pr
      where pr.id = p.provider_id) as location_updated_at,
    p.work_mode
  from public.public_provider_profiles p
  where p.provider_id = p_provider_id
  limit 1;
end;
$$;

revoke all on function public.get_provider_details(uuid) from public, anon;
grant execute on function public.get_provider_details(uuid) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 7) get_map_providers — يظهر الورش الجاهزة فقط + work_mode
-- ---------------------------------------------------------------------------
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
      -- الفردي لا يظهر قبل أن يعلن وضعه.
      and (pr.org_type = 'company' or pr.work_mode is not null)
      -- ورشة بدون أي وحدة قابلة للتشغيل لا تظهر للعملاء.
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
end;
$function$;

revoke all on function public.get_map_providers(double precision, double precision, text, double precision) from public, anon;
grant execute on function public.get_map_providers(double precision, double precision, text, double precision) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 8) sos_fallback_providers — رقم ونش بوحدة ونش نشطة فقط
-- ---------------------------------------------------------------------------
create or replace function public.sos_fallback_providers(
  p_latitude double precision,
  p_longitude double precision
)
returns table(full_name text, workshop_name text, phone_number text, distance_meters double precision)
language sql
stable
security definer
set search_path to ''
as $function$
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
  where v.services @> array['crane']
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
              and us.service_type_id = 'crane'
         )
    )
  order by distance_meters asc
  limit 5;
$function$;

revoke all on function public.sos_fallback_providers(double precision, double precision) from public, anon;
grant execute on function public.sos_fallback_providers(double precision, double precision) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 9) get_my_org — جاهزية الحساب للوحة المزوّد (فردي وشركة)
-- ---------------------------------------------------------------------------
create or replace function public.get_my_org()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org                public.providers;
  v_units_total        integer;
  v_units_active       integer;
  v_units_staffed      integer;
  v_units_with_vehicle integer;
  v_units_with_services integer;
  v_primary_unit       uuid;
  v_missing            text[] := '{}';
  v_ready              boolean;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then
    raise exception 'NOT_PROVIDER';
  end if;

  select count(*),
         count(*) filter (where u.status = 'active'),
         count(*) filter (where u.status = 'active' and u.driver_id is not null),
         count(*) filter (where u.status = 'active' and u.make is not null and u.model is not null),
         count(*) filter (
           where u.status = 'active'
             and exists (
               select 1 from public.provider_unit_specializations us where us.unit_id = u.id
             )
         )
    into v_units_total, v_units_active, v_units_staffed,
         v_units_with_vehicle, v_units_with_services
    from public.provider_units u
   where u.provider_id = v_org.id;

  select u.id into v_primary_unit
    from public.provider_units u
   where u.provider_id = v_org.id
   order by (u.status = 'active') desc, u.created_at asc
   limit 1;

  if v_org.org_type = 'individual' and v_org.work_mode is null then
    v_missing := array_append(v_missing, 'declare_work_mode');
  end if;

  if v_units_total = 0 then
    v_missing := array_append(v_missing, 'add_unit');
  else
    if v_units_staffed = 0 then
      v_missing := array_append(v_missing, 'assign_driver');
    end if;
    if (
         v_org.org_type = 'company'
         or v_org.work_mode = 'own_vehicle'
       )
       and v_units_with_vehicle = 0 then
      v_missing := array_append(v_missing, 'unit_vehicle');
    end if;
    if v_units_with_services = 0 then
      v_missing := array_append(v_missing, 'unit_specializations');
    end if;
  end if;

  v_ready := coalesce(array_length(v_missing, 1), 0) = 0;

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
    'primary_unit_id', v_primary_unit
  );
end;
$function$;

revoke all on function public.get_my_org() from public, anon;
grant execute on function public.get_my_org() to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 10) set_my_work_mode — إعلان/تعديل وضع العمل للفردي (مع عربية الملك)
-- ---------------------------------------------------------------------------
create or replace function public.set_my_work_mode(
  p_mode          text,
  p_vehicle_make  text default null,
  p_vehicle_model text default null,
  p_vehicle_year  integer default null,
  p_vehicle_plate text default null,
  p_vehicle_color text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org      public.providers;
  v_unit_id  uuid;
  v_make     text;
  v_model    text;
  v_plate    text;
  v_color    text;
  v_cur_make text;
  v_cur_model text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then raise exception 'NOT_PROVIDER'; end if;
  if coalesce(v_org.org_type, 'individual') <> 'individual' then
    raise exception 'NOT_INDIVIDUAL_ACCOUNT';
  end if;
  if p_mode is null or p_mode not in ('own_vehicle', 'rental', 'workshop_only') then
    raise exception 'INVALID_WORK_MODE';
  end if;

  v_make  := nullif(btrim(coalesce(p_vehicle_make, '')), '');
  v_model := nullif(btrim(coalesce(p_vehicle_model, '')), '');
  v_plate := nullif(btrim(coalesce(p_vehicle_plate, '')), '');
  v_color := nullif(btrim(coalesce(p_vehicle_color, '')), '');

  -- الوحدة الحالية (إن وجدت) ومركبتها المسجلة: حفظ الوضع دون إعادة اختيار
  -- العربية لا يجب أن يفشل، ما دامت الوحدة مسجّلة بالفعل.
  select u.id,
         nullif(btrim(u.make), ''),
         nullif(btrim(u.model), '')
    into v_unit_id, v_cur_make, v_cur_model
    from public.provider_units u
   where u.provider_id = auth.uid()
   order by (u.status = 'active') desc, u.created_at asc
   limit 1;

  if p_mode = 'own_vehicle'
     and (coalesce(v_make, v_cur_make) is null
          or coalesce(v_model, v_cur_model) is null) then
    raise exception 'WORK_MODE_REQUIRES_VEHICLE';
  end if;

  update public.providers
     set work_mode = p_mode,
         has_vehicle = (p_mode = 'own_vehicle'),
         vehicle_specs = case when p_mode = 'own_vehicle' then vehicle_specs else null end,
         -- «ورشة فقط» تفرض موقعي؛ والخروج منها يعيد النطاق الأوسع بدل أن
         -- يبقى الحساب محصوراً في «في الورشة» بلا أن يلاحظ السبب.
         support_scope = case
           when p_mode = 'workshop_only' then 'on_site'::public.support_scope
           when coalesce(v_org.work_mode, '') = 'workshop_only'
                and support_scope = 'on_site' then 'both'::public.support_scope
           else support_scope
         end
   where id = auth.uid();

  if v_unit_id is null then
    insert into public.provider_units (
      provider_id, driver_id, status, label,
      is_online, latitude, longitude, location_accuracy, location_updated_at
    ) values (
      auth.uid(), auth.uid(), 'active', 'الوحدة 1',
      coalesce(v_org.is_online, false), v_org.latitude, v_org.longitude,
      v_org.location_accuracy, v_org.location_updated_at
    )
    returning id into v_unit_id;

    insert into public.provider_unit_specializations (unit_id, service_type_id)
    select v_unit_id, ps.service_type_id
      from public.provider_specializations ps
     where ps.provider_id = auth.uid()
    on conflict do nothing;
  end if;

  if p_mode = 'own_vehicle' then
    v_cur_make := coalesce(v_make, v_cur_make);
    v_cur_model := coalesce(v_model, v_cur_model);

    update public.provider_units
       set make = v_cur_make,
           model = v_cur_model,
           year = coalesce(p_vehicle_year, year),
           plate_number = coalesce(v_plate, plate_number),
           color = coalesce(v_color, color),
           updated_at = now()
     where id = v_unit_id;

    -- صف واحد فقط لبيانات العربية: الحفظ المتكرر لا يكرر الصفوف.
    delete from public.provider_car_details where provider_id = auth.uid();
    insert into public.provider_car_details (
      provider_id, make, model, year, plate_number, color, created_at
    ) values (
      auth.uid(), v_cur_make, v_cur_model, p_vehicle_year, v_plate, v_color, now()
    );
  else
    update public.provider_units
       set make = null,
           model = null,
           year = null,
           plate_number = null,
           color = null,
           updated_at = now()
     where id = v_unit_id;

    -- لا نُبقي بيانات عربية قديمة تُوحي بعربية ملك.
    delete from public.provider_car_details where provider_id = auth.uid();
  end if;

  return public.get_my_org();
end;
$function$;

revoke all on function public.set_my_work_mode(text, text, text, integer, text, text) from public, anon;
grant execute on function public.set_my_work_mode(text, text, text, integer, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 11) handle_new_user — استقبال work_mode للفردي وفرض كونه موقعياً عند اللزوم
-- ---------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
    v_full_name      text;
    v_phone_number   text;
    v_national_id    text;
    v_role_text      text;
    v_role           public.user_role;
    v_email          text;
    v_has_vehicle    boolean;
    v_specializations text[];
    v_support_scope  public.support_scope;
    v_workshop_name  text;
    v_address        text;
    v_lat            text;
    v_lon            text;
    v_lat_num        double precision;
    v_lon_num        double precision;
    v_existing_role  text;
    v_org_type       text;
    v_commercial_reg text;
    v_work_mode      text;
begin
    if NEW.raw_user_meta_data ->> 'signup_source' = 'admin_dashboard' then
        insert into public.unverified_account_exemptions (user_id, reason)
        values (NEW.id, 'admin dashboard control account')
        on conflict (user_id) do nothing;
        return new;
    end if;

    v_full_name    := NEW.raw_user_meta_data ->> 'full_name';
    v_phone_number := public.normalize_phone(NEW.raw_user_meta_data ->> 'phone_number');
    v_national_id  := NEW.raw_user_meta_data ->> 'national_id';
    v_role_text    := NEW.raw_user_meta_data ->> 'role';
    v_workshop_name := NEW.raw_user_meta_data ->> 'workshop_name';
    v_address       := NEW.raw_user_meta_data ->> 'address';
    v_lat           := NEW.raw_user_meta_data ->> 'latitude';
    v_lon           := NEW.raw_user_meta_data ->> 'longitude';

    if v_role_text is null or btrim(v_role_text) = '' then
        raise exception 'MISSING_ROLE: a role (car_owner, provider or driver) is required at signup';
    end if;

    if v_role_text not in ('car_owner', 'provider', 'driver') then
        raise exception 'INVALID_ROLE: role % is not a valid signup role (expected car_owner, provider or driver)', v_role_text;
    end if;

    v_role := v_role_text::public.user_role;

    if NEW.email is null or NEW.email = '' then
        v_email := coalesce(v_phone_number, '') || '@mahwar.app';
    else
        v_email := NEW.email;
    end if;

    if v_role = 'provider'::public.user_role then
        v_org_type := lower(coalesce(nullif(btrim(NEW.raw_user_meta_data ->> 'org_type'), ''), 'individual'));
        if v_org_type not in ('individual', 'company') then
            raise exception 'INVALID_ORG_TYPE: org_type must be individual or company';
        end if;

        v_commercial_reg := nullif(btrim(coalesce(NEW.raw_user_meta_data ->> 'commercial_reg_no', '')), '');
        if v_org_type = 'company' and v_commercial_reg is null then
            raise exception 'MISSING_COMMERCIAL_REG: commercial registration number is required for company accounts';
        end if;
        if v_org_type <> 'company' then
            v_commercial_reg := null;
        end if;

        -- وضع العمل للفردي. حساب الشركة وضعه = وحداته، فلا يُخزَّن له هنا.
        if v_org_type = 'individual' then
            v_work_mode := lower(nullif(btrim(coalesce(NEW.raw_user_meta_data ->> 'work_mode', '')), ''));
            if v_work_mode is not null and v_work_mode not in ('own_vehicle', 'rental', 'workshop_only') then
                raise exception 'INVALID_WORK_MODE: work_mode must be own_vehicle, rental or workshop_only';
            end if;
            if v_work_mode = 'own_vehicle' and (
                 not coalesce((NEW.raw_user_meta_data ->> 'has_vehicle')::boolean, false)
                 or nullif(btrim(coalesce(NEW.raw_user_meta_data ->> 'vehicle_make', '')), '') is null
                 or nullif(btrim(coalesce(NEW.raw_user_meta_data ->> 'vehicle_model', '')), '') is null
               ) then
                raise exception 'WORK_MODE_REQUIRES_VEHICLE: own_vehicle requires a registered service vehicle';
            end if;
        end if;

        if v_national_id is null or btrim(v_national_id) = '' then
            raise exception 'MISSING_NATIONAL_ID: national ID is required for provider accounts';
        end if;

        if v_workshop_name is null or btrim(v_workshop_name) = '' then
            raise exception 'MISSING_WORKSHOP_NAME: workshop name is required for provider accounts';
        end if;

        if v_address is null or btrim(v_address) = '' then
            raise exception 'MISSING_ADDRESS: workshop address is required for provider accounts';
        end if;

        if v_lat is null or btrim(v_lat) = '' then
            raise exception 'MISSING_LATITUDE: latitude location is required for provider accounts';
        end if;

        if v_lon is null or btrim(v_lon) = '' then
            raise exception 'MISSING_LONGITUDE: longitude location is required for provider accounts';
        end if;

        begin
            v_lat_num := v_lat::double precision;
            v_lon_num := v_lon::double precision;
        exception when others then
            raise exception 'INVALID_LOCATION: latitude/longitude must be numeric';
        end;

        if v_lat_num < -90 or v_lat_num > 90 then
            raise exception 'INVALID_LATITUDE: latitude must be between -90 and 90';
        end if;

        if v_lon_num < -180 or v_lon_num > 180 then
            raise exception 'INVALID_LONGITUDE: longitude must be between -180 and 180';
        end if;

        v_specializations := array(
            select btrim(x)
            from jsonb_array_elements_text(
                coalesce(NEW.raw_user_meta_data -> 'specializations', '[]'::jsonb)
            ) as t(x)
            where btrim(x) <> ''
        );

        if array_length(v_specializations, 1) is null then
            raise exception 'MISSING_SPECIALIZATION: at least one specialization is required for provider accounts';
        end if;
    end if;

    if v_role = 'driver'::public.user_role then
        if v_national_id is null or btrim(v_national_id) = '' then
            raise exception 'MISSING_NATIONAL_ID: national ID is required for driver accounts';
        end if;
    end if;

    if v_phone_number is not null and v_phone_number != '' then
        select p.role::text into v_existing_role
        from public.profiles p
        where p.phone_number = v_phone_number
           or public.normalize_phone(p.phone_number) = v_phone_number
        limit 1;

        if v_existing_role is not null then
            raise exception 'ACCOUNT_EXISTS_AS:%', v_existing_role;
        end if;
    end if;

    if v_national_id is not null and v_national_id <> '' then
        if exists (
            select 1 from public.profiles
            where translate(national_id, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹'::text, '01234567890123456789'::text) =
                  translate(v_national_id, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹'::text, '01234567890123456789'::text)
        ) then
            raise exception 'NATIONAL_ID_EXISTS: national ID is already registered';
        end if;
    end if;

    v_support_scope := case
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'emergency' then 'emergency'::public.support_scope
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'roadside' then 'emergency'::public.support_scope
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'on_site' then 'on_site'::public.support_scope
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'onsite' then 'on_site'::public.support_scope
        else 'both'::public.support_scope
    end;

    -- ورشة/معدات بدون عربية خدمة = خدمة موقعية فقط، مهما اختار العميل.
    if v_work_mode = 'workshop_only' then
        v_support_scope := 'on_site'::public.support_scope;
    end if;

    insert into public.profiles (
        id, email, full_name, phone_number, national_id, role, created_at, updated_at
    ) values (
        NEW.id,
        v_email,
        coalesce(v_full_name, split_part(v_email, '@', 1), 'مستخدم'),
        v_phone_number,
        case when v_national_id = '' then null else v_national_id end,
        v_role,
        now(),
        now()
    );

    if v_role = 'provider'::public.user_role then
        v_has_vehicle := v_org_type <> 'company' and (
            v_work_mode = 'own_vehicle'
            or (
              v_work_mode is null
              and coalesce((NEW.raw_user_meta_data ->> 'has_vehicle')::boolean, false)
            )
        );

        -- عميل قديم أرسل has_vehicle دون work_mode: نعتبره عربية ملك.
        if v_org_type = 'individual' and v_work_mode is null and v_has_vehicle then
            v_work_mode := 'own_vehicle';
        end if;

        insert into public.providers (
            id, workshop_name, address, latitude, longitude, support_scope,
            has_vehicle, vehicle_specs, org_type, commercial_reg_no, work_mode, created_at
        ) values (
            NEW.id,
            v_workshop_name,
            v_address,
            v_lat_num,
            v_lon_num,
            v_support_scope,
            v_has_vehicle,
            case when v_org_type = 'company' then null else NEW.raw_user_meta_data ->> 'vehicle_specs' end,
            v_org_type,
            v_commercial_reg,
            case when v_org_type = 'company' then null else v_work_mode end,
            now()
        );

        if v_has_vehicle then
            insert into public.provider_car_details (
                provider_id, make, model, year, plate_number, color, created_at
            ) values (
                NEW.id,
                NEW.raw_user_meta_data ->> 'vehicle_make',
                NEW.raw_user_meta_data ->> 'vehicle_model',
                nullif(NEW.raw_user_meta_data ->> 'vehicle_year', '')::integer,
                NEW.raw_user_meta_data ->> 'vehicle_plate',
                NEW.raw_user_meta_data ->> 'vehicle_color',
                now()
            );
        end if;

        insert into public.provider_specializations (provider_id, service_type_id)
        select NEW.id, s
        from unnest(v_specializations) as s;
    end if;

    if v_role = 'car_owner'::public.user_role then
        if NEW.raw_user_meta_data ->> 'vehicle_trim_id' is null
           or btrim(NEW.raw_user_meta_data ->> 'vehicle_trim_id') = '' then
            raise exception 'MISSING_VEHICLE: a vehicle is required for car_owner accounts';
        end if;

        if NEW.raw_user_meta_data ->> 'vehicle_model_year' is null
           or btrim(NEW.raw_user_meta_data ->> 'vehicle_model_year') = '' then
            raise exception 'MISSING_VEHICLE_YEAR: vehicle model year is required';
        end if;

        if NEW.raw_user_meta_data ->> 'vehicle_color_id' is null
           or btrim(NEW.raw_user_meta_data ->> 'vehicle_color_id') = '' then
            raise exception 'MISSING_VEHICLE_COLOR: vehicle color is required';
        end if;

        insert into public.vehicles (
            user_id, trim_id, model_year, color_id,
            plate_letters, plate_digits, is_default, created_at
        ) values (
            NEW.id,
            NEW.raw_user_meta_data ->> 'vehicle_trim_id',
            nullif(NEW.raw_user_meta_data ->> 'vehicle_model_year', '')::integer,
            NEW.raw_user_meta_data ->> 'vehicle_color_id',
            nullif(btrim(NEW.raw_user_meta_data ->> 'vehicle_plate_letters'), ''),
            nullif(btrim(NEW.raw_user_meta_data ->> 'vehicle_plate_digits'), ''),
            true,
            now()
        );
    end if;

    return new;
end;
$function$;
