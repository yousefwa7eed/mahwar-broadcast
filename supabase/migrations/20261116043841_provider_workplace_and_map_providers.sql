-- =============================================================================
-- Applied to the live project as migration version 20261116043841.
--
-- بند 25: وضع المزوّد وموقع العمل على خريطة الخدمات
--
-- القرار (2026-11-16): لا عمود تصنيف جديد — نعيد استخدام support_scope القائم
-- (emergency | on_site | both). نضيف إحداثيات "موقع العمل" منفصلة عن نبضة
-- GPS الحيّة: الإسناد وSOS يعتمدان location الحيّ، وخريطة الخدمات تعتمد موقع
-- الورشة الثابت. مزوّد الطوارئ فقط لا يظهر على الخريطة.
--
-- get_nearest_providers لا يُلمس (عقد الإسناد في التطبيق).
-- get_map_providers جديد: يقرأ من public_provider_profiles (المصدر الواحد
-- للتقييمات والخدمات) وينضم لـ providers لأعمدة موقع العمل.
-- =============================================================================

begin;

alter table public.providers
  add column if not exists workplace_lat double precision,
  add column if not exists workplace_lng double precision,
  add column if not exists workplace_address text,
  add column if not exists workplace_set_at timestamptz;

alter table public.providers
  drop constraint if exists providers_workplace_lat_range,
  drop constraint if exists providers_workplace_lng_range;

alter table public.providers
  add constraint providers_workplace_lat_range
    check (workplace_lat is null or workplace_lat between -90 and 90),
  add constraint providers_workplace_lng_range
    check (workplace_lng is null or workplace_lng between -180 and 180);

-- backfill للمزوّدين الحاليين غير الطوارئ: موقعهم الحالي هو أقرب تقدير لورشهم
-- (وحتى يحدّثوه من التطبيق). مزوّد الطوارئ فقط يبقى بلا موقع عمل.
update public.providers
set workplace_lat = latitude,
    workplace_lng = longitude,
    workplace_set_at = now()
where support_scope <> 'emergency'
  and workplace_lat is null
  and latitude is not null
  and longitude is not null;

-- المزوّد وحده يضبط موقع ورشته (الورشة لا تتغيّر بـ GPS، فهي كتابة صريحة).
create or replace function public.set_provider_workplace(
  p_lat double precision,
  p_lng double precision,
  p_address text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid  uuid := auth.uid();
  v_addr text := nullif(btrim(coalesce(p_address, '')), '');
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not exists (select 1 from public.providers pr where pr.id = v_uid) then
    raise exception 'NOT_PROVIDER';
  end if;
  if p_lat is null or p_lng is null then
    raise exception 'WORKPLACE_LOCATION_REQUIRED';
  end if;
  if p_lat < -90 or p_lat > 90 then
    raise exception 'INVALID_LATITUDE';
  end if;
  if p_lng < -180 or p_lng > 180 then
    raise exception 'INVALID_LONGITUDE';
  end if;
  if v_addr is not null and char_length(v_addr) > 200 then
    v_addr := left(v_addr, 200);
  end if;

  update public.providers
  set workplace_lat = p_lat,
      workplace_lng = p_lng,
      workplace_address = v_addr,
      workplace_set_at = now()
  where id = v_uid;
end;
$function$;

revoke all on function public.set_provider_workplace(double precision, double precision, text)
  from public, anon;
grant execute on function public.set_provider_workplace(double precision, double precision, text)
  to authenticated;

-- خريطة الخدمات: الورش فقط، بإحداثيات موقع العمل. latitude/longitude في
-- النتيجة هما موقع العمل نفسه حتى تعمل بقية الشاشة بلا تعديل.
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
  avatar_url text
)
language plpgsql
stable
security definer
set search_path = ''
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
      p.avatar_url
    from public.public_provider_profiles p
    join public.providers pr on pr.id = p.provider_id
    where pr.workplace_lat is not null
      and pr.workplace_lng is not null
      and p.support_scope <> 'emergency'
      and (
        service_filter is null
        or service_filter = any (p.services)
      )
  ) q
  where q.distance_meters <= max_distance_meters
  order by q.is_busy asc, q.distance_meters asc;
end;
$function$;

revoke all on function public.get_map_providers(double precision, double precision, text, double precision)
  from public, anon;
grant execute on function public.get_map_providers(double precision, double precision, text, double precision)
  to authenticated;

commit;
