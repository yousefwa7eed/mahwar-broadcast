-- سجل أحداث الطلب المؤكدة: يغذّي بطاقة «آخر الأحداث» في التطبيق
-- (أُرسل/تنبيه/اطّلاع/عرض سعر/تأكيد/إتمام/رفض/إلغاء) بتوقيت الخادم.
--
-- threat model:
--  · أحداث الحضور (اطّلاع المزوّد) قد تُستغل كتتبّع لحظي، لذلك:
--    - العميل لا يعرض حدث 'viewed' أثناء انتظار الطلب (pending)؛ يظهر فقط
--      بعد أن يرد المزوّد — القرار في الواجهة، والحدث نفسه لا يحمل موقعاً.
--    - اطّلاع واحد فقط لكل طلب (فهرس فريد جزئي) فلا يصبح سلسلة نبضات.
--  · الكتابة من الدوال والمشغلات (SECURITY DEFINER) حصراً؛ لا سياسات
--    INSERT/UPDATE/DELETE للعميل، فلا يمكن تلفيق أو حذف أحداث.
--  · القراءة لطرفي الطلب فقط عبر EXISTS على orders (نفس RLS الخاصة بالطلب).
--
-- applied to live project trgesfzojaoirutkkfcs as 20261113154340.

create table public.order_events (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  event text not null check (event in (
    'notified','viewed','priced','confirmed','completed',
    'rejected_provider','rejected_owner','cancelled'
  )),
  actor_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create index order_events_order_created_idx
  on public.order_events (order_id, created_at);

-- اطّلاع واحد فقط لكل طلب حتى لو فتح المزوّد الشاشة مرات.
create unique index order_events_single_viewed_idx
  on public.order_events (order_id) where event = 'viewed';

alter table public.order_events enable row level security;

create policy "Order participants read events"
  on public.order_events for select
  to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = order_events.order_id
        and (o.car_owner_id = auth.uid() or o.provider_id = auth.uid())
    )
  );

revoke all on public.order_events from anon;
revoke insert, update, delete on public.order_events from authenticated;
grant select on public.order_events to authenticated;

-- 1) تنبيه المزوّد عند إرسال الطلب → 'notified'.
create or replace function public.record_notification_order_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.order_events (order_id, event)
  values (new.order_id, 'notified');
  return new;
end;
$$;

create trigger trg_notifications_record_order_event
after insert on public.notifications
for each row
when (new.type = 'new_order' and new.order_id is not null)
execute function public.record_notification_order_event();

-- 2) انتقالات حالة الطلب → الأحداث المقابلة، بممثل العملية إن وُجد.
create or replace function public.record_order_status_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_event text;
begin
  v_event := case new.status
    when 'priced' then 'priced'
    when 'confirmed' then 'confirmed'
    when 'completed' then 'completed'
    when 'rejected_by_provider' then 'rejected_provider'
    when 'rejected_by_owner' then 'rejected_owner'
    when 'cancelled' then 'cancelled'
    else null
  end;
  if v_event is null then
    return new;
  end if;
  insert into public.order_events (order_id, event, actor_id)
  values (new.id, v_event, auth.uid());
  return new;
end;
$$;

create trigger trg_orders_record_status_event
after update of status on public.orders
for each row
when (new.status is distinct from old.status)
execute function public.record_order_status_event();

-- 3) اطّلاع المزوّد: يستدعيه التطبيق عند فتح شاشة التتبع كمزوّد.
-- المزوّد المسند فقط، وأول مرة فقط (on conflict do nothing).
create or replace function public.mark_order_viewed(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_provider uuid;
begin
  select o.provider_id into v_provider
  from public.orders o
  where o.id = p_order_id;

  if v_provider is null or v_provider <> auth.uid() then
    raise exception 'NOT_PROVIDER: only the assigned provider can mark this order viewed';
  end if;

  insert into public.order_events (order_id, event, actor_id)
  values (p_order_id, 'viewed', auth.uid())
  on conflict do nothing;
end;
$$;

revoke all on function public.mark_order_viewed(uuid) from public;
revoke all on function public.mark_order_viewed(uuid) from anon;
grant execute on function public.mark_order_viewed(uuid) to authenticated;
