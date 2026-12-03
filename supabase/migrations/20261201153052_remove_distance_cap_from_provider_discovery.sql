-- 20261201153052 — إزالة حد المسافة عن اكتشاف المزوّدين وطلبهم.
-- مُطبَّقة على المشروع الحي يدويًا عبر SQL Editor (2026-12-01).
--
-- القرار: خريطة الخدمات وقائمة طلب المزوّدين بلا حد مسافة — المزوّد المؤهل
-- لا يُستثنى بالمسافة مهما بَعُد عن العميل.
--
-- التغيير الوحيد في كل دالة: قيمة الافتراضي 50000 → 20037508
-- (= π × نصف قطر earthdistance ≈ أقصى مسافة دائرية عظمى = «الجميع»).
-- الأجسام منقولة حرفيًا من آخر نسخة حيّة (20261130044448).
--
-- لماذا تغيير افتراضي is_provider_eligible_for_order مهم:
--   create_order_for_provider يناديها بلا وسيط مسافة، فكان الافتراضي 50 كم
--   يرفض الطلب بـPROVIDER_UNAVAILABLE لمزوّد ظاهر على القائمة لكنه أبعد.
--
-- SOS مقصود أن يبقى 50 كم: _sos_pick_provider يمرّر 50000 صراحةً، فلا يتأثر
-- بهذا الافتراضي (قرار المالك 2026-12-01).

create or replace function public.is_provider_eligible_for_order(
  p_provider_id         uuid,
  p_service_type_id     text,
  p_owner_lat           double precision,
  p_owner_lng           double precision,
  p_max_distance_meters double precision default 20037508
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

create or replace function public.get_nearest_providers(
  user_lat double precision,
  user_lng double precision,
  service_filter text default null,
  max_distance_meters double precision default 20037508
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

  -- مسار الديمو: للمراجع فقط.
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

create or replace function public.get_map_providers(
  user_lat double precision,
  user_lng double precision,
  service_filter text default null,
  max_distance_meters double precision default 20037508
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
