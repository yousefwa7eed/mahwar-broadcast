-- =============================================================================
-- Applied to the live project as 20261113175609.
--
-- Hardening after running the security/performance advisors on the live project
-- once 20261113171644 + 20261113171707 were applied.
--
-- ── 1) flag_stalled_provider_orders() was executable by `anon` ────────────────
-- The previous migration revoked EXECUTE from `public, authenticated`, which
-- removes the implicit PUBLIC grant but NOT the explicit per-role grants that
-- Supabase's default privileges add on every new function in `public`:
--
--   pg_proc.proacl = {postgres=X/postgres, anon=X/postgres, service_role=X/postgres}
--
-- So an unauthenticated caller could POST /rest/v1/rpc/flag_stalled_provider_orders
-- and make a SECURITY DEFINER function scan all confirmed orders and insert
-- notifications (each notification fans out to FCM through pg_net). Nothing
-- secret leaks — the dedup by (order_id, type) stops push spam and every insert
-- is a notification the watchdog would have produced a minute later anyway —
-- but it is unauthenticated write access to a cron-only path, plus a free CPU
-- lever for anyone with the public anon key. Close it.
--
-- ── 2) notifications had no secondary index ───────────────────────────────────
-- The table had only its primary key. Two hot paths were sequential scans:
--   * the per-minute watchdog dedup probe
--       not exists (select 1 from notifications where order_id = … and type = …)
--   * the app itself: the notifications list
--       where user_id = … order by created_at desc limit 50
--     and the unread badge count (where user_id = … and is_read = false).
-- Neither is a security issue; both grow linearly with the table while the
-- watchdog is a fixed per-minute cost. Two small indexes on a low-write table
-- are cheaper than the scans they replace.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1) Cron-only function: no role except the owner/service may call it.
-- -----------------------------------------------------------------------------
revoke execute on function public.flag_stalled_provider_orders() from anon;


-- -----------------------------------------------------------------------------
-- 2) Indexes for the watchdog probe and the app's notifications screens.
--    Partial on order_id so the (few) order-less notifications stay out.
-- -----------------------------------------------------------------------------
create index if not exists notifications_order_type_idx
  on public.notifications (order_id, type)
  where order_id is not null;

create index if not exists notifications_user_created_idx
  on public.notifications (user_id, created_at desc);


-- =============================================================================
-- VERIFICATION (read-only)
-- =============================================================================
-- anon must be gone, authenticated must never have been there:
--   select p.proname, p.proacl::text
--   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--   where n.nspname = 'public' and p.proname = 'flag_stalled_provider_orders';
--   -- expect: {postgres=X/postgres,service_role=X/postgres}
--
--   select has_function_privilege('anon',
--     'public.flag_stalled_provider_orders()', 'execute');            -- false
--   select has_function_privilege('authenticated',
--     'public.flag_stalled_provider_orders()', 'execute');            -- false
--
-- Indexes present:
--   select indexname from pg_indexes
--   where schemaname = 'public' and tablename = 'notifications';
--   -- expect notifications_pkey + the two new ones
