-- =============================================================================
-- Reverts the 25-minute warning and the 30-minute automatic close.
--
-- Product decision (2026-11-14): the app must never close a confirmed order on
-- its own. A long trip, traffic, fuel, or any real-world delay must not be
-- treated as abandonment. The strongest thing the platform does is let the
-- OWNER cancel after 15 minutes of provider silence. Silence alerts stay.
--
-- Kept deliberately: public.order_events.reason. The currently released app
-- reads that column in the order-history screen, so dropping it now would
-- break every installed build. It is simply no longer written; it can be
-- dropped in a later release.
-- =============================================================================

-- 1) Stop the cron job and remove the auto-close function entirely.
DO $$
BEGIN
  PERFORM cron.unschedule('close-unresponsive-confirmed-orders');
EXCEPTION WHEN OTHERS THEN
  NULL;
END $$;

DROP FUNCTION IF EXISTS public.close_unresponsive_confirmed_orders();

-- 2) Restore the original 5/15-minute watchdog (no 25-minute branch).
CREATE OR REPLACE FUNCTION public.flag_stalled_provider_orders()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_first  integer := 0;
  v_final  integer := 0;
BEGIN
  -- (أ) أول تنبيه: 5 دقائق من التأكيد بلا أي نقطة موقع، أو 8 دقائق منذ آخر نقطة.
  WITH targets AS (
    SELECT o.id, o.provider_id, o.service_type_id
    FROM public.orders o
    LEFT JOIN public.order_provider_locations l ON l.order_id = o.id
    WHERE o.status = 'confirmed'
      AND o.provider_id IS NOT NULL
      AND (
        (l.updated_at IS NULL AND o.updated_at < now() - interval '5 minutes')
        OR (l.updated_at IS NOT NULL AND l.updated_at < now() - interval '8 minutes')
      )
      AND NOT EXISTS (
        SELECT 1 FROM public.notifications n
        WHERE n.order_id = o.id AND n.type = 'order_location_required'
      )
  ),
  inserted AS (
    INSERT INTO public.notifications (user_id, order_id, type, metadata)
    SELECT
      t.provider_id,
      t.id,
      'order_location_required',
      jsonb_build_object(
        'service_type_id', t.service_type_id,
        'service_name',
          (SELECT st.name_ar FROM public.service_types st WHERE st.id = t.service_type_id)
      )
    FROM targets t
    RETURNING 1
  )
  SELECT count(*) INTO v_first FROM inserted;

  -- (هـ) التنبيه الأخير: 15 دقيقة صمت كامل — العميل صار قادراً على الإلغاء.
  WITH targets AS (
    SELECT o.id, o.provider_id, o.service_type_id
    FROM public.orders o
    LEFT JOIN public.order_provider_locations l ON l.order_id = o.id
    WHERE o.status = 'confirmed'
      AND o.provider_id IS NOT NULL
      AND coalesce(l.updated_at, o.updated_at) < now() - interval '15 minutes'
      AND NOT EXISTS (
        SELECT 1 FROM public.notifications n
        WHERE n.order_id = o.id AND n.type = 'order_cancel_pending'
      )
  ),
  inserted AS (
    INSERT INTO public.notifications (user_id, order_id, type, metadata)
    SELECT
      t.provider_id,
      t.id,
      'order_cancel_pending',
      jsonb_build_object(
        'service_type_id', t.service_type_id,
        'service_name',
          (SELECT st.name_ar FROM public.service_types st WHERE st.id = t.service_type_id)
      )
    FROM targets t
    RETURNING 1
  )
  SELECT count(*) INTO v_final FROM inserted;

  RETURN v_first + v_final;
END;
$$;

COMMENT ON FUNCTION public.flag_stalled_provider_orders() IS
  'Cron-only. Nudges the provider at 5 minutes of silence and warns both the provider and the owner at 15. Never closes an order.';

REVOKE EXECUTE ON FUNCTION public.flag_stalled_provider_orders() FROM public, anon, authenticated;
