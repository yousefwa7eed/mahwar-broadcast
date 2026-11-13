-- Default privileges in the public schema grant authenticated TRIGGER/TRUNCATE/
-- REFERENCES on new tables. TRUNCATE is not covered by RLS, so revoke
-- everything and re-grant only what the client needs (read its own order's
-- events). service_role keeps its bypass for admin tooling.
--
-- applied to live project trgesfzojaoirutkkfcs as 20261113154415.

revoke all on public.order_events from authenticated;
revoke all on public.order_events from anon;
grant select on public.order_events to authenticated;
