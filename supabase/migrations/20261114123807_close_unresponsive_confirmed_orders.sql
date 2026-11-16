-- Applied to the live project as 20261114123807 (verified against
-- supabase_migrations.schema_migrations).
--
-- A confirmed order whose provider disappears (closed the app, force-stopped
-- it, lost the phone) must never hang forever on the customer.
--
-- Signal of life: the last row in public.order_provider_locations, falling back
-- to orders.updated_at (confirmation time) when no row ever came.
--
-- Timeline (minutes since last signal):
--    5  → push to the provider only                       (already live)
--    8  → owner warning in the app, client-side            (already live)
--   15  → owner may cancel; last push to the provider      (already live)
--   25  → NEW: push to both sides "closes in 5 minutes"
--   30  → NEW: cancelled automatically, both sides notified
--
-- Why 30 is not arbitrary: provider_complete_order already refuses a provider
-- location older than 5 minutes, so an order with 30 minutes of silence cannot
-- be completed by that provider any more — it is dead, not merely quiet.
--
-- Threat model:
--  · Both new functions are cron-only SECURITY DEFINER; no client may call them.
--  · No new client-writable surface: the customer still cannot cancel before
--    the 15-minute mark, and this job only reads location freshness.
--  · order_events.reason is written only by the cron-only SECURITY DEFINER
--    function after it closes the order, never by a client, so the
--    cancellation caption cannot be forged.
--  · record_order_status_event() is deliberately NOT touched: the reason is
--    attached to the order_events row the trigger already wrote, which keeps
--    the shared trigger exactly as it was.

-- ---------------------------------------------------------------------------
-- 1) order_events.reason — a cancellation now needs to say *why* it happened.
-- ---------------------------------------------------------------------------
alter table public.order_events
  add column if not exists reason text;

comment on column public.order_events.reason is
  'System-only cause for automatic transitions: provider_unresponsive (confirmed order closed after 30 min of silence). NULL for client-driven events and for expired pending windows (actor_id IS NULL already marks those as automatic).';

-- ---------------------------------------------------------------------------
-- 2) flag_stalled_provider_orders — add the 25-minute "closes in 5" warning,
--    addressed to BOTH sides. The 5/15 branches are unchanged.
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
  v_soon   integer := 0;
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

  -- (و) 25 دقيقة: إنذار للطرفين قبل الإغلاق التلقائي بخمس دقائق.
  with targets as (
    select o.id, o.car_owner_id, o.provider_id, o.service_type_id
    from public.orders o
    left join public.order_provider_locations l on l.order_id = o.id
    where o.status = 'confirmed'
      and o.provider_id is not null
      and coalesce(l.updated_at, o.updated_at) < now() - interval '25 minutes'
      and not exists (
        select 1 from public.notifications n
        where n.order_id = o.id
          and n.type in ('order_closing_soon', 'order_closing_soon_owner')
      )
  ),
  inserted as (
    insert into public.notifications (user_id, order_id, type, metadata)
    select s.user_id, s.order_id, s.type, s.metadata
    from (
      select
        t.provider_id as user_id,
        t.id as order_id,
        'order_closing_soon'::text as type,
        jsonb_build_object(
          'service_type_id', t.service_type_id,
          'service_name',
            (select st.name_ar from public.service_types st where st.id = t.service_type_id)
        ) as metadata
      from targets t
      union all
      select
        t.car_owner_id,
        t.id,
        'order_closing_soon_owner',
        jsonb_build_object(
          'service_type_id', t.service_type_id,
          'service_name',
            (select st.name_ar from public.service_types st where st.id = t.service_type_id)
        )
      from targets t
    ) s
    where exists (select 1 from public.profiles p where p.id = s.user_id)
    returning 1
  )
  select count(*) into v_soon from inserted;

  return v_first + v_final + v_soon;
end;
$$;

comment on function public.flag_stalled_provider_orders() is
  'Cron-only. Pushes the provider at 5 min and 15 min of silence on a confirmed order, then warns both sides at 25 min that the order closes automatically at 30.';

revoke execute on function public.flag_stalled_provider_orders() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3) close_unresponsive_confirmed_orders — the actual 30-minute gate.
-- ---------------------------------------------------------------------------
create or replace function public.close_unresponsive_confirmed_orders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_closed jsonb;
  v_count  integer := 0;
begin
  with updated as (
    update public.orders o
       set status = 'cancelled',
           respond_deadline = null,
           updated_at = now()
      from (
        select o2.id
        from public.orders o2
        left join public.order_provider_locations l on l.order_id = o2.id
        where o2.status = 'confirmed'
          and o2.provider_id is not null
          and coalesce(l.updated_at, o2.updated_at) < now() - interval '30 minutes'
      ) t
     where o.id = t.id
       and o.status = 'confirmed'
    returning o.id, o.car_owner_id, o.provider_id, o.service_type_id
  )
  select jsonb_agg(to_jsonb(updated)) into v_closed from updated;

  if v_closed is null then
    return 0;
  end if;

  -- سبب الإغلاق على حدث الإلغاء الذي كتبه التريجر للتو (سطر واحد لكل طلب).
  update public.order_events e
     set reason = 'provider_unresponsive'
   where e.event = 'cancelled'
     and e.reason is null
     and e.order_id in (
       select (row->>'id')::uuid from jsonb_array_elements(v_closed) as row
     );

  -- العميل: الطلب أُغلق من أجله، والخطوة التالية عنده هي اختيار مزوّد آخر.
  insert into public.notifications (user_id, order_id, type, metadata)
  select
    (row->>'car_owner_id')::uuid,
    (row->>'id')::uuid,
    'order_unresponsive_cancelled',
    jsonb_build_object(
      'service_type_id', row->>'service_type_id',
      'service_name',
        (select st.name_ar from public.service_types st where st.id = row->>'service_type_id')
    )
  from jsonb_array_elements(v_closed) as row
  where exists (
    select 1 from public.profiles p
    where p.id = (row->>'car_owner_id')::uuid
  );

  -- المزوّد: يعرف أن الطلب سقط من يده وسببه.
  insert into public.notifications (user_id, order_id, type, metadata)
  select
    (row->>'provider_id')::uuid,
    (row->>'id')::uuid,
    'order_cancelled',
    jsonb_build_object(
      'by', 'system',
      'service_type_id', row->>'service_type_id',
      'service_name',
        (select st.name_ar from public.service_types st where st.id = row->>'service_type_id')
    )
  from jsonb_array_elements(v_closed) as row
  where exists (
    select 1 from public.profiles p
    where p.id = (row->>'provider_id')::uuid
  );

  v_count := jsonb_array_length(v_closed);
  return v_count;
end;
$$;

comment on function public.close_unresponsive_confirmed_orders() is
  'Cron-only. Cancels confirmed orders with 30 minutes of provider silence, notifies both sides, and records the cancellation reason on the order_events row written by the orders status trigger.';

revoke all on function public.close_unresponsive_confirmed_orders() from public, anon, authenticated;

select cron.schedule(
  'close-unresponsive-confirmed-orders',
  '* * * * *',
  'select public.close_unresponsive_confirmed_orders();'
);
