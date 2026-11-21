-- ============================================================================
-- استبعاد مزوّدي «مكان فقط» (on_site) من مسارات إرسال الطوارئ.
-- (applied as 20261120220946)
--
-- support_scope = 'on_site' يعني الورشة تستقبل العملاء في مكانها فقط ولا
-- تتحرك على الطريق. قبل هذا الترحيل كانت get_map_providers وحدها تحترم هذا
-- الاختيار، بينما قائمة المزوّدين الأقرب لطلبات الطريق واختيار SOS كانا
-- يرشّحان ورش «مكان فقط» رغم أن صاحبها لم يوافق على تغطية الطوارئ أصلًا.
--
-- النطاق مقصود أن يكون ضيقًا:
--   * get_nearest_providers — قائمة المرشحين لطلبات الطريق.
--   * _sos_pick_provider    — اختيار المزوّد لطلب SOS على السيرفر.
-- ولا نلمس is_provider_eligible_for_order نفسها لأن create_order_for_provider
-- يشترك فيها للطلب المباشر من خريطة الخدمات/صفحة تفاصيل المزوّد، ومزوّد
-- «مكان فقط» يجب أن يظل قابلًا للطلب المباشر هناك (العميل يزوره في الورشة).
-- ============================================================================

-- 1) قائمة المزوّدين الأقرب: تُستبعد ورش «مكان فقط». بقية المنطق (الأهلية،
--    الترتيب، الأعمدة المُعادة) كما هي حرفيًا من النسخة السابقة.
CREATE OR REPLACE FUNCTION public.get_nearest_providers(user_lat double precision, user_lng double precision, service_filter text DEFAULT NULL::text, max_distance_meters double precision DEFAULT 50000)
 RETURNS TABLE(provider_id uuid, full_name text, phone_number text, workshop_name text, address text, latitude double precision, longitude double precision, distance_meters double precision, support_scope support_scope, has_vehicle boolean, is_online boolean, is_busy boolean, avg_rating double precision, rating_count bigint, services text[], location_updated_at timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
      -- مزوّد «مكان فقط» لا يُرقّى لطلبات الطريق.
      and p.support_scope <> 'on_site'
  )
  select * from ranked
  order by is_busy asc, distance_meters asc;
end;
$function$;

-- 2) محدّد SOS: نفس الاستبعاد في قائمة المرشحين قبل الحساب والترتيب.
CREATE OR REPLACE FUNCTION public._sos_pick_provider(p_latitude double precision, p_longitude double precision, p_service_type_id text, p_excluded uuid[] DEFAULT '{}'::uuid[])
 RETURNS TABLE(provider_id uuid, score double precision, distance_meters double precision, breakdown jsonb)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
      -- مزوّد «مكان فقط» لا يصلح لنداء الطوارئ.
      and v.support_scope <> 'on_site'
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
$function$;
