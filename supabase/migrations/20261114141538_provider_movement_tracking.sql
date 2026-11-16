-- =============================================================================
-- Provider movement analysis for confirmed orders.
--
-- The owner-facing app can only see the latest point. Judging "did he move",
-- "is he moving toward me" and "is he wandering" needs history, so this adds an
-- append-only point stream (written by the existing SECURITY DEFINER RPC) and a
-- once-a-minute cron that classifies each confirmed order.
--
-- States (priority order):
--   silent      no point for 7 min (or none since confirmation passed 7 min)
--   arrived     within 400 m of the customer
--   stationary  no hop >= 50 m for 10 min, but points are still fresh
--   wandering   >= 500 m walked, net progress < 150 m, straightness < 0.3
--   approaching net progress >= 200 m toward the customer
--   moving      anything else
--   unknown     confirmed < 7 min ago and no point yet (not silence yet)
--
-- The platform never closes an order from this. It only informs both sides.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1) Distance helper (metres). Pure math, revoked from every client role.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._meters_between(
  p_lat1 double precision,
  p_lng1 double precision,
  p_lat2 double precision,
  p_lng2 double precision
) RETURNS double precision
LANGUAGE sql
IMMUTABLE
STRICT
SET search_path = ''
AS $fn$
  SELECT 2 * 6371000 * asin(sqrt(
    power(sin(radians((p_lat2 - p_lat1) / 2)), 2) +
    cos(radians(p_lat1)) * cos(radians(p_lat2)) *
    power(sin(radians((p_lng2 - p_lng1) / 2)), 2)
  ));
$fn$;

REVOKE ALL ON FUNCTION public._meters_between(double precision, double precision, double precision, double precision)
  FROM public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) Append-only point history. No client can read or write it directly:
--    it is written by update_provider_order_location (SECURITY DEFINER) and
--    read only by the cron function below.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.order_provider_location_points (
  id bigserial PRIMARY KEY,
  order_id uuid NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
  provider_id uuid NOT NULL,
  latitude double precision NOT NULL,
  longitude double precision NOT NULL,
  accuracy double precision,
  recorded_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS order_provider_location_points_order_time_idx
  ON public.order_provider_location_points (order_id, recorded_at DESC);

ALTER TABLE public.order_provider_location_points ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.order_provider_location_points FROM public, anon, authenticated;

COMMENT ON TABLE public.order_provider_location_points IS
  'Provider location history for movement analysis. Server-only: RLS on, no policies, no client grants. Pruned daily by refresh_order_tracking_states().';

-- ---------------------------------------------------------------------------
-- 3) Current classification per confirmed order. Participants may read their
--    own order row; only the cron function writes.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.order_tracking_state (
  order_id uuid PRIMARY KEY REFERENCES public.orders(id) ON DELETE CASCADE,
  state text NOT NULL DEFAULT 'unknown',
  net_m double precision,
  path_m double precision,
  straightness double precision,
  still_for_seconds integer,
  last_signal_at timestamptz,
  evaluated_at timestamptz NOT NULL DEFAULT now(),
  last_owner_notified_state text,
  last_owner_notified_at timestamptz,
  last_provider_notified_state text,
  last_provider_notified_at timestamptz,
  CONSTRAINT order_tracking_state_state_check CHECK (
    state IN ('unknown', 'silent', 'arrived', 'stationary', 'wandering', 'approaching', 'moving')
  )
);

ALTER TABLE public.order_tracking_state ENABLE ROW LEVEL SECURITY;

CREATE POLICY "order_tracking_state_participants_read"
  ON public.order_tracking_state
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.orders o
      WHERE o.id = order_tracking_state.order_id
        AND (o.car_owner_id = auth.uid() OR o.provider_id = auth.uid())
    )
  );

GRANT SELECT ON public.order_tracking_state TO authenticated;

-- ---------------------------------------------------------------------------
-- 4) Append a point on every accepted provider location update.
--    Throttle: at most one point per 30 s unless the phone moved >= 25 m.
--    The RPC body is otherwise unchanged. CREATE OR REPLACE keeps its grants.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.update_provider_order_location(
  p_order_id uuid,
  p_lat double precision,
  p_lng double precision,
  p_accuracy double precision DEFAULT NULL
) RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid    uuid := auth.uid();
  v_status public.order_status;
  v_last   timestamptz;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'NOT_AUTHENTICATED';
  END IF;

  SELECT o.status
    INTO v_status
    FROM public.orders o
   WHERE o.id = p_order_id
     AND o.provider_id = v_uid;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'NOT_ASSIGNED';
  END IF;

  IF v_status <> 'confirmed' THEN
    RAISE EXCEPTION 'ORDER_NOT_ACTIVE';
  END IF;

  IF p_lat IS NULL OR p_lat < -90 OR p_lat > 90 THEN
    RAISE EXCEPTION 'INVALID_LATITUDE';
  END IF;

  IF p_lng IS NULL OR p_lng < -180 OR p_lng > 180 THEN
    RAISE EXCEPTION 'INVALID_LONGITUDE';
  END IF;

  IF p_accuracy IS NOT NULL AND p_accuracy < 0 THEN
    RAISE EXCEPTION 'INVALID_ACCURACY';
  END IF;

  -- حدّ المعدل: التجاهل الصامت مقصود، أحدث قيمة تصل في المحاولة التالية.
  SELECT l.updated_at
    INTO v_last
    FROM public.order_provider_locations l
   WHERE l.order_id = p_order_id;

  IF v_last IS NOT NULL AND now() - v_last < interval '5 seconds' THEN
    RETURN;
  END IF;

  INSERT INTO public.order_provider_locations (order_id, latitude, longitude, accuracy, updated_at)
  VALUES (p_order_id, p_lat, p_lng, p_accuracy, now())
  ON CONFLICT (order_id) DO UPDATE
    SET latitude   = excluded.latitude,
        longitude  = excluded.longitude,
        accuracy   = excluded.accuracy,
        updated_at = excluded.updated_at;

  -- تاريخ النقاط: صف كل 30 ثانية، أو فوراً لو تحرك 25 متراً.
  INSERT INTO public.order_provider_location_points
    (order_id, provider_id, latitude, longitude, accuracy)
  SELECT p_order_id, v_uid, p_lat, p_lng, p_accuracy
  WHERE NOT EXISTS (
    SELECT 1
      FROM public.order_provider_location_points pt
     WHERE pt.order_id = p_order_id
       AND pt.recorded_at > now() - interval '30 seconds'
       AND public._meters_between(pt.latitude, pt.longitude, p_lat, p_lng) < 25
  );
END;
$$;

-- ---------------------------------------------------------------------------
-- 5) Cron: classify every confirmed order, notify on state changes, prune.
-- ---------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.refresh_order_tracking_states()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_evaluated integer := 0;
BEGIN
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
  ),
  stated AS (
    SELECT m.*,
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
           END AS state
      FROM metrics m
  )
  INSERT INTO public.order_tracking_state AS s (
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
    FROM stated t
  ON CONFLICT (order_id) DO UPDATE
    SET state             = excluded.state,
        net_m             = excluded.net_m,
        path_m            = excluded.path_m,
        straightness      = excluded.straightness,
        still_for_seconds = excluded.still_for_seconds,
        last_signal_at    = excluded.last_signal_at,
        evaluated_at      = now()
  RETURNING 1;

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

SELECT cron.schedule(
  'refresh-order-tracking-states',
  '* * * * *',
  'select public.refresh_order_tracking_states();'
);
