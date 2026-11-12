-- =============================================================================
-- Expose provider busy-ness to the client (discovery + details) and rank busy last
--
-- Why:
--   The owner should not have to tap a busy provider to learn he is busy. Both
--   read-only public RPCs now return `is_busy` = the provider has an order in
--   status 'confirmed' (the same definition the write guards use in
--   20261112053329 / 20261112055955).
--
--   get_nearest_providers additionally orders busy providers LAST, regardless of
--   distance — a nearest-but-busy provider is still shown (never hidden), just
--   demoted so the list never looks empty.
--
-- Return type changes -> DROP + CREATE (same pattern as 20261015000000).
-- No behavior change to the filters: eligibility remains is_online + service +
-- distance + logout grace; busy-ness only affects ordering and the client UI.
-- =============================================================================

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
  location_updated_at timestamptz
)
language plpgsql
security definer
set search_path = ''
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
        where pr.id = p.provider_id) as location_updated_at
    from public.public_provider_profiles p
    where public.is_provider_eligible_for_order(
            p.provider_id, service_filter, user_lat, user_lng, max_distance_meters
          )
  )
  select * from ranked
  order by is_busy asc, distance_meters asc;
end;
$$;

comment on function public.get_nearest_providers(double precision, double precision, text, double precision) is
  'Nearby online providers for an owner. Returns is_busy (has a confirmed order); busy providers are ordered last regardless of distance. No freshness filtering.';

revoke all on function public.get_nearest_providers(double precision, double precision, text, double precision) from public, anon;
grant execute on function public.get_nearest_providers(double precision, double precision, text, double precision) to authenticated;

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
  location_updated_at timestamptz
)
language plpgsql
security definer
set search_path = ''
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
      where pr.id = p.provider_id) as location_updated_at
  from public.public_provider_profiles p
  where p.provider_id = p_provider_id
  limit 1;
end;
$$;

comment on function public.get_provider_details(uuid) is
  'Full public profile for one provider, including is_busy (has a confirmed order).';

revoke all on function public.get_provider_details(uuid) from public, anon;
grant execute on function public.get_provider_details(uuid) to authenticated;
