-- =============================================================================
-- Applied to the live project as 20261113171707.
--
-- Stall watchdog + owner escape hatch for a confirmed order whose provider went
-- silent (closed the app, turned location off, or never started moving).
--
-- The only reliable signal we have is the last row in
-- public.order_provider_locations (added by
-- 20261113171644_provider_live_location_and_location_guard.sql). Absence of that
-- signal is a probability, not proof — a provider may be driving with the app in
-- his pocket — so every threshold below is deliberately generous:
--
--   t+5 min   → push to the PROVIDER only: "your confirmed order has no fresh
--               location". Matches provider_complete_order's own 5-minute
--               freshness requirement, so the nudge is actionable.
--   t+8 min   → the owner's app shows a warning (client-side, computed from the
--               same table — no server write needed).
--   t+15 min  → second push to the provider ("the customer is about to cancel")
--               AND the owner may cancel with owner_cancel_confirmed_order.
--
-- "Silence" is measured from the last provider location, falling back to
-- orders.updated_at (= confirmation time for a confirmed order) when no location
-- row has ever arrived. This is exactly what the client computes too.
--
-- Both notifications are sent once per order (dedup by notification type), so a
-- provider who recovers and stalls again is not spammed.
-- =============================================================================


-- ---------------------------------------------------------------------------
-- 1) flag_stalled_provider_orders() — cron-only, runs every minute.
--    Only touches the provider's notifications; the owner UI is computed
--    client-side from order_provider_locations.
-- ---------------------------------------------------------------------------
create or replace function public.flag_stalled_provider_orders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_first  integer := 0;
  v_final  integer := 0;
begin
  -- (أ) أول تنبيه: 5 دقائق من التأكيد بلا أي نقطة موقع، أو 8 دقائق منذ آخر نقطة.
  with targets as (
    select o.id, o.provider_id, o.service_type_id
    from public.orders o
    left join public.order_provider_locations l on l.order_id = o.id
    where o.status = 'confirmed'
      and o.provider_id is not null
      and (
        (l.updated_at is null and o.updated_at < now() - interval '5 minutes')
        or (l.updated_at is not null and l.updated_at < now() - interval '8 minutes')
      )
      and not exists (
        select 1 from public.notifications n
        where n.order_id = o.id and n.type = 'order_location_required'
      )
  ),
  inserted as (
    insert into public.notifications (user_id, order_id, type, metadata)
    select
      t.provider_id,
      t.id,
      'order_location_required',
      jsonb_build_object(
        'service_type_id', t.service_type_id,
        'service_name',
          (select st.name_ar from public.service_types st where st.id = t.service_type_id)
      )
    from targets t
    returning 1
  )
  select count(*) into v_first from inserted;

  -- (هـ) التنبيه الأخير: 15 دقيقة صمت كامل — العميل صار قادراً على الإلغاء.
  with targets as (
    select o.id, o.provider_id, o.service_type_id
    from public.orders o
    left join public.order_provider_locations l on l.order_id = o.id
    where o.status = 'confirmed'
      and o.provider_id is not null
      and coalesce(l.updated_at, o.updated_at) < now() - interval '15 minutes'
      and not exists (
        select 1 from public.notifications n
        where n.order_id = o.id and n.type = 'order_cancel_pending'
      )
  ),
  inserted as (
    insert into public.notifications (user_id, order_id, type, metadata)
    select
      t.provider_id,
      t.id,
      'order_cancel_pending',
      jsonb_build_object(
        'service_type_id', t.service_type_id,
        'service_name',
          (select st.name_ar from public.service_types st where st.id = t.service_type_id)
      )
    from targets t
    returning 1
  )
  select count(*) into v_final from inserted;

  return v_first + v_final;
end;
$$;

comment on function public.flag_stalled_provider_orders() is
  'Cron-only. Pushes the provider at 5 min (no/frozen location on a confirmed order) and at 15 min (owner may now cancel). Never notifies the owner — the owner UI is computed client-side from order_provider_locations.';

-- Cron-only function: not meant to be called by clients.
revoke execute on function public.flag_stalled_provider_orders() from public, authenticated;

select cron.schedule(
  'flag-stalled-provider-orders',
  '* * * * *',
  'select public.flag_stalled_provider_orders();'
);


-- ---------------------------------------------------------------------------
-- 2) owner_cancel_confirmed_order(p_order_id)
--    The owner's only way out of a confirmed order whose provider vanished.
--    Server-side gate: the provider must have been silent for >= 15 minutes
--    (same definition as the watchdog), otherwise PROVIDER_NOT_STALLED.
--    This prevents using it as a free "change my mind" cancel after the
--    provider has accepted and started moving.
--
--    Frees one of the owner's 2 active-order slots immediately (active = not
--    final), notifies the assigned provider, and the AFTER UPDATE trigger from
--    the live-location migration clears order_provider_locations for the order.
-- ---------------------------------------------------------------------------
create or replace function public.owner_cancel_confirmed_order(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner        uuid;
  v_provider     uuid;
  v_service      text;
  v_status       text;
  v_confirmed_at timestamptz;
  v_last_loc     timestamptz;
  v_affected     integer;
begin
  select car_owner_id, provider_id, service_type_id, status, updated_at
    into v_owner, v_provider, v_service, v_status, v_confirmed_at
  from public.orders
  where id = p_order_id;

  if v_owner is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  if v_owner <> auth.uid() then
    raise exception 'NOT_OWNER';
  end if;

  if v_status <> 'confirmed' then
    raise exception 'ORDER_NOT_CONFIRMED';
  end if;

  select l.updated_at into v_last_loc
  from public.order_provider_locations l
  where l.order_id = p_order_id;

  -- آخر إشارة حياة: آخر نقطة موقع، أو لحظة التأكيد لو لم تصل أي نقطة.
  if coalesce(v_last_loc, v_confirmed_at) > now() - interval '15 minutes' then
    raise exception 'PROVIDER_NOT_STALLED';
  end if;

  -- Atomic: a concurrent completion/cancel must win instead of being clobbered.
  update public.orders
     set status = 'cancelled',
         respond_deadline = null,
         updated_at = now()
   where id = p_order_id
     and status = 'confirmed';

  get diagnostics v_affected = row_count;
  if v_affected = 0 then
    raise exception 'ORDER_NOT_CONFIRMED';
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_provider,
    p_order_id,
    'order_cancelled',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name',
        (select st.name_ar from public.service_types st where st.id = v_service),
      'by', 'owner',
      'reason', 'provider_unresponsive'
    )
  );
end;
$$;

revoke all on function public.owner_cancel_confirmed_order(uuid) from public, anon;
grant execute on function public.owner_cancel_confirmed_order(uuid) to authenticated;


-- ---------------------------------------------------------------------------
-- 3) Verification (read-only, run after applying)
-- ---------------------------------------------------------------------------
-- Cron job registered once:
--   select jobname, schedule, active from cron.job
--   where jobname = 'flag-stalled-provider-orders';
--
-- Functions exist with the right security:
--   select p.proname, p.prosecdef, p.proconfig
--   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--   where n.nspname = 'public'
--     and p.proname in ('flag_stalled_provider_orders',
--                       'owner_cancel_confirmed_order');
--
-- Manual dry run (safe: it only inserts provider notifications):
--   select public.flag_stalled_provider_orders();
--
-- Grants: authenticated may call only the cancel RPC:
--   select has_function_privilege('authenticated',
--     'public.owner_cancel_confirmed_order(uuid)', 'execute'),          -- true
--          has_function_privilege('authenticated',
--     'public.flag_stalled_provider_orders()', 'execute');              -- false
