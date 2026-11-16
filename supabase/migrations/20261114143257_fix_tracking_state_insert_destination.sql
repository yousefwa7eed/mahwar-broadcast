-- إصلاح: PL/pgSQL يعامل الجملة التي تبدأ بـ WITH (ثم INSERT … RETURNING) كاستعلام
-- بلا وجهة للنتيجة، فيفشل الكرون:
--   query has no destination for result data
-- الحل: نضع الـCTE داخل استعلام فرعي في FROM، فيصبح الأمر الأعلى INSERT
-- (لا RETURNING)، ونأخذ العدد من GET DIAGNOSTICS ROW_COUNT.
CREATE OR REPLACE FUNCTION public.refresh_order_tracking_states()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_evaluated integer := 0;
BEGIN
  INSERT INTO public.order_tracking_state (
    order_id, state, net_m, path_m, straightness, still_for_seconds, last_signal_at, evaluated_at
  )
  SELECT t.id,
         t.state,
         t.net_m,
         t.path_m,
         CASE WHEN t.path_m > 0 THEN greatest(least(t.net_m / t.path_m, 1), 0) END,
         t.still_for_seconds,
         t.last_at,
         now()
    FROM (
      WITH active AS (
        SELECT o.id,
               o.provider_id,
               o.car_owner_id,
               o.service_type_id,
               o.latitude  AS dest_lat,
               o.longitude AS dest_lng,
               coalesce(o.updated_at, o.created_at) AS confirmed_at
          FROM public.orders o
         WHERE o.status = 'confirmed'
           AND o.provider_id IS NOT NULL
           AND o.latitude IS NOT NULL
           AND o.longitude IS NOT NULL
      ),
      pts AS (
        SELECT p.order_id,
               p.latitude,
               p.longitude,
               p.recorded_at,
               lag(p.latitude)  OVER w AS prev_lat,
               lag(p.longitude) OVER w AS prev_lng
          FROM public.order_provider_location_points p
          JOIN active a ON a.id = p.order_id
         WHERE p.recorded_at >= now() - interval '6 hours'
        WINDOW w AS (PARTITION BY p.order_id ORDER BY p.recorded_at)
      ),
      hops AS (
        SELECT order_id,
               latitude,
               longitude,
               recorded_at,
               CASE WHEN prev_lat IS NOT NULL
                    THEN public._meters_between(prev_lat, prev_lng, latitude, longitude)
               END AS hop_m
          FROM pts
      ),
      agg AS (
        SELECT h.order_id,
               count(*) AS n,
               min(h.recorded_at) AS first_at,
               max(h.recorded_at) AS last_at,
               coalesce(sum(CASE WHEN h.hop_m >= 20 THEN h.hop_m ELSE 0 END), 0) AS path_m,
               max(h.recorded_at) FILTER (WHERE h.hop_m >= 50) AS last_move_at,
               (array_agg(h.latitude  ORDER BY h.recorded_at))[1]      AS start_lat,
               (array_agg(h.longitude ORDER BY h.recorded_at))[1]      AS start_lng,
               (array_agg(h.latitude  ORDER BY h.recorded_at DESC))[1] AS now_lat,
               (array_agg(h.longitude ORDER BY h.recorded_at DESC))[1] AS now_lng
          FROM hops h
         GROUP BY h.order_id
      ),
      metrics AS (
        SELECT a.id,
               a.provider_id,
               a.car_owner_id,
               a.service_type_id,
               a.confirmed_at,
               g.n,
               g.last_at,
               coalesce(g.path_m, 0) AS path_m,
               CASE WHEN g.n IS NULL THEN NULL ELSE
                 public._meters_between(g.start_lat, g.start_lng, a.dest_lat, a.dest_lng)
                 - public._meters_between(g.now_lat,   g.now_lng,   a.dest_lat, a.dest_lng)
               END AS net_m,
               CASE WHEN g.n IS NULL THEN NULL ELSE
                 public._meters_between(g.now_lat, g.now_lng, a.dest_lat, a.dest_lng)
               END AS d_now,
               CASE WHEN g.n IS NULL THEN NULL ELSE
                 extract(epoch FROM (now() - coalesce(g.last_move_at, g.first_at)))::int
               END AS still_for_seconds
          FROM active a
          LEFT JOIN agg g ON g.order_id = a.id
      )
      SELECT m.id,
             CASE
               WHEN m.n IS NULL AND now() - m.confirmed_at < interval '7 minutes' THEN 'unknown'
               WHEN m.n IS NULL THEN 'silent'
               WHEN m.last_at < now() - interval '7 minutes' THEN 'silent'
               WHEN m.d_now <= 400 THEN 'arrived'
               WHEN m.still_for_seconds >= 600 THEN 'stationary'
               WHEN m.path_m >= 500
                    AND m.net_m < 150
                    AND (m.net_m / nullif(m.path_m, 0)) < 0.3 THEN 'wandering'
               WHEN m.net_m >= 200 THEN 'approaching'
               ELSE 'moving'
             END AS state,
             m.net_m,
             m.path_m,
             m.still_for_seconds,
             m.last_at
        FROM metrics m
    ) t
  ON CONFLICT (order_id) DO UPDATE
    SET state             = excluded.state,
        net_m             = excluded.net_m,
        path_m            = excluded.path_m,
        straightness      = excluded.straightness,
        still_for_seconds = excluded.still_for_seconds,
        last_signal_at    = excluded.last_signal_at,
        evaluated_at      = now();

  GET DIAGNOSTICS v_evaluated = ROW_COUNT;

  -- العميل: «واقف مكانه» أو «بيتحرك ومش بيقرب». مرة واحدة عند تغيّر الحالة،
  -- وبفاصل 20 دقيقة على الأقل حتى لا يتحول التنبيه لإزعاج.
  WITH eligible AS (
    SELECT s.order_id, s.state, s.still_for_seconds,
           o.car_owner_id, o.service_type_id
      FROM public.order_tracking_state s
      JOIN public.orders o ON o.id = s.order_id
     WHERE o.status = 'confirmed'
       AND s.state IN ('stationary', 'wandering')
       AND s.state <> coalesce(s.last_owner_notified_state, '')
       AND (s.last_owner_notified_at IS NULL
            OR s.last_owner_notified_at < now() - interval '20 minutes')
  )
  INSERT INTO public.notifications (user_id, order_id, type, metadata)
  SELECT e.car_owner_id,
         e.order_id,
         CASE e.state WHEN 'stationary' THEN 'order_provider_stationary'
                      ELSE 'order_provider_wandering' END,
         jsonb_build_object(
           'service_type_id', e.service_type_id,
           'service_name',
             (SELECT st.name_ar FROM public.service_types st WHERE st.id = e.service_type_id),
           'minutes', CASE WHEN e.state = 'stationary'
                           THEN (e.still_for_seconds / 60) END
         )
    FROM eligible e
   WHERE EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = e.car_owner_id);

  -- المزوّد: نفس الحالتين بلغة توجيهية محايدة.
  WITH eligible AS (
    SELECT s.order_id, s.state,
           o.provider_id, o.service_type_id
      FROM public.order_tracking_state s
      JOIN public.orders o ON o.id = s.order_id
     WHERE o.status = 'confirmed'
       AND s.state IN ('stationary', 'wandering')
       AND s.state <> coalesce(s.last_provider_notified_state, '')
       AND (s.last_provider_notified_at IS NULL
            OR s.last_provider_notified_at < now() - interval '20 minutes')
  )
  INSERT INTO public.notifications (user_id, order_id, type, metadata)
  SELECT e.provider_id,
         e.order_id,
         CASE e.state WHEN 'stationary' THEN 'order_stationary_reminder'
                      ELSE 'order_route_reminder' END,
         jsonb_build_object(
           'service_type_id', e.service_type_id,
           'service_name',
             (SELECT st.name_ar FROM public.service_types st WHERE st.id = e.service_type_id)
         )
    FROM eligible e
   WHERE EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = e.provider_id);

  -- بصمة التنبيه: نفس شرط الإرسال أعلاه.
  UPDATE public.order_tracking_state s
     SET last_owner_notified_state = s.state,
         last_owner_notified_at    = now()
    FROM public.orders o
   WHERE o.id = s.order_id
     AND o.status = 'confirmed'
     AND s.state IN ('stationary', 'wandering')
     AND s.state <> coalesce(s.last_owner_notified_state, '')
     AND (s.last_owner_notified_at IS NULL
          OR s.last_owner_notified_at < now() - interval '20 minutes');

  UPDATE public.order_tracking_state s
     SET last_provider_notified_state = s.state,
         last_provider_notified_at    = now()
    FROM public.orders o
   WHERE o.id = s.order_id
     AND o.status = 'confirmed'
     AND s.state IN ('stationary', 'wandering')
     AND s.state <> coalesce(s.last_provider_notified_state, '')
     AND (s.last_provider_notified_at IS NULL
          OR s.last_provider_notified_at < now() - interval '20 minutes');

  -- تنظيف: تاريخ الطلبات المنتهية يمسح بعد يوم، وأي نقطة أقدم من أسبوع.
  DELETE FROM public.order_provider_location_points p
   USING public.orders o
   WHERE p.order_id = o.id
     AND o.status IN ('completed', 'cancelled', 'rejected_by_provider', 'rejected_by_owner')
     AND p.recorded_at < now() - interval '1 day';

  DELETE FROM public.order_provider_location_points
   WHERE recorded_at < now() - interval '7 days';

  DELETE FROM public.order_tracking_state s
   USING public.orders o
   WHERE s.order_id = o.id
     AND o.status IN ('completed', 'cancelled', 'rejected_by_provider', 'rejected_by_owner')
     AND s.evaluated_at < now() - interval '1 day';

  RETURN v_evaluated;
END;
$$;

COMMENT ON FUNCTION public.refresh_order_tracking_states() IS
  'Cron-only. Classifies provider movement for confirmed orders, emits stationary/wandering notifications to both sides on state change, and prunes old points. Never closes an order.';

REVOKE ALL ON FUNCTION public.refresh_order_tracking_states() FROM public, anon, authenticated;
