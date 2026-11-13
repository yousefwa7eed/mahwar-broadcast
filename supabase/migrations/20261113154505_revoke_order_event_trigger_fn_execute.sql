-- Trigger functions fire only as triggers; no role needs EXECUTE on them.
-- These were created with the default PUBLIC EXECUTE grant and inherited
-- through anon/authenticated — revoke to keep the surface minimal.
--
-- applied to live project trgesfzojaoirutkkfcs as 20261113154505.

revoke all on function public.record_notification_order_event() from public;
revoke all on function public.record_notification_order_event() from anon;
revoke all on function public.record_notification_order_event() from authenticated;
revoke all on function public.record_order_status_event() from public;
revoke all on function public.record_order_status_event() from anon;
revoke all on function public.record_order_status_event() from authenticated;
