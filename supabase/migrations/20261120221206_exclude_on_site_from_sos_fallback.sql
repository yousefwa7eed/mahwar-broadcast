-- ============================================================================
-- استكمال نفس قرار 20261120220946: قائمة أرقام SOS الاحتياطية.
-- (applied as 20261120221206)
--
-- sos_fallback_providers تعرض للعميل أرقام أوناش مسجّلة «كخيار أخير» بعد
-- نفاد محاولتي SOS. كانت ترشّح أي مزوّد خدماته تشمل crane في نطاق 50 كم
-- دون النظر إلى support_scope، فتظهر ورش «مكان فقط» كأوناش نجدة رغم أن
-- أصحابها لم يوافقوا على التحرك للطريق. نستبعدهم بنفس شرط مسارات SOS.
-- بقية المنطق (الترتيب، الحد 5، الأعمدة) كما هو حرفيًا.
-- ============================================================================

CREATE OR REPLACE FUNCTION public.sos_fallback_providers(p_latitude double precision, p_longitude double precision)
 RETURNS TABLE(full_name text, workshop_name text, phone_number text, distance_meters double precision)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
    -- مزوّد «مكان فقط» ليس ونش نجدة.
    and v.support_scope <> 'on_site'
    and v.phone_number is not null
    and public.earth_distance(
          public.ll_to_earth(p_latitude, p_longitude),
          public.ll_to_earth(v.latitude, v.longitude)
        ) <= 50000
  order by distance_meters asc
  limit 5;
$function$;
