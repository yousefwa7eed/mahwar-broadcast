-- خريطة الموقع العام: نقاط الورش فقط
-- Public site map: workshop pins only.
--
-- التغيير عن النسخة الأولى (20261117235536):
--   * لا تظهر إلا ورشة سجّلها المزوّد بنفسه عبر set_provider_workplace
--     (workplace_set_at غير فارغ)، وليست إحداثيات موروثة.
--   * المزوّدون من نوع emergency لا يظهرون — لا ورشة لهم أصلًا.
--   * يشترط أن يكون الحساب مزوّدًا فعليًا (profiles.role = 'provider')
--     وأن يكون هاتفه موثّقًا.
--
-- Threat model (باقي القيود كما هي): لا هاتف، ولا اسم كامل، ولا عنوان نصي،
-- ولا الموقع الحي (latitude/longitude). الإحداثيات تُقرَّب لخانتين عشريتين
-- (~1 كم) داخل الدالة. الاسم يُسقط إن كان فارغًا أو يشبه رقم هاتف.
-- الرابط الذي تُبنى منه صورة QR في الموقع هو mahwar://provider?id=<uuid>
-- (provider_deep_link.dart) — لا يحمل أي رمز دخول ولا يسمح بكتابة.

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
  join public.profiles pr on pr.id = p.id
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
    and p.workplace_set_at is not null
    and coalesce(p.support_scope::text, 'both') <> 'emergency'
    and pr.role = 'provider'
    and pr.phone_verified_at is not null
  order by coalesce(rt.rating_count, 0) desc, p.created_at;
$$;

revoke all on function public.public_provider_map() from public;
grant execute on function public.public_provider_map() to anon, authenticated;
