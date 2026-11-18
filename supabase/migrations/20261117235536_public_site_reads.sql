-- قراءة عامة لموقع mahwar.app: أرقام مجمّعة + نقاط ورش المزوّدين
-- Public, anon-executable reads for the marketing site (mahwar.app).
-- Applied to the live project as 20261117235536.
--
-- Threat model:
--   * A visitor gets aggregate counts and *workshop* locations only.
--   * Never the live heartbeat (providers.latitude/longitude), phone numbers,
--     full names or free-text addresses.
--   * Coordinates are rounded to 2 decimals (~1 km) before leaving the DB.
--   * workshop_name is user-typed free text, so it is dropped when it looks
--     like it contains a phone number (7+ digits, Western or Arabic-Indic).
--   * SECURITY DEFINER with a fixed search_path; no RLS bypass for anything
--     beyond these two reads.

create or replace function public.public_site_stats()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'completed_orders', (select count(*) from public.orders where status = 'completed'),
    'ratings_count',    (select count(*) from public.ratings where review_status = 'approved'),
    'services_count',   (select count(*) from public.service_types)
  );
$$;

revoke all on function public.public_site_stats() from public;
grant execute on function public.public_site_stats() to anon, authenticated;

create or replace function public.public_provider_map()
returns table (
  provider_id   uuid,
  workshop_name text,
  services      text[],
  avg_rating    numeric,
  rating_count  bigint,
  lat           double precision,
  lng           double precision
)
language sql
stable
security definer
set search_path = public
as $$
  select
    p.id,
    case
      when btrim(coalesce(p.workshop_name, '')) = '' then null
      when coalesce(p.workshop_name, '') ~ '([0-9]{7,}|[٠-٩]{7,})' then null
      else btrim(p.workshop_name)
    end as workshop_name,
    coalesce(sp.services, '{}'::text[]) as services,
    round(coalesce(rt.avg_rating, 0)::numeric, 1) as avg_rating,
    coalesce(rt.rating_count, 0) as rating_count,
    round(p.workplace_lat::numeric, 2)::double precision as lat,
    round(p.workplace_lng::numeric, 2)::double precision as lng
  from public.providers p
  left join (
    select r.provider_id,
           avg(r.rating)::double precision as avg_rating,
           count(*) as rating_count
    from public.ratings r
    where r.counted_in_average
      and r.review_status = 'approved'
    group by r.provider_id
  ) rt on rt.provider_id = p.id
  left join (
    select ps.provider_id,
           array_agg(ps.service_type_id order by ps.service_type_id) as services
    from public.provider_specializations ps
    group by ps.provider_id
  ) sp on sp.provider_id = p.id
  where p.workplace_lat is not null
    and p.workplace_lng is not null
  order by coalesce(rt.rating_count, 0) desc, p.created_at;
$$;

revoke all on function public.public_provider_map() from public;
grant execute on function public.public_provider_map() to anon, authenticated;
