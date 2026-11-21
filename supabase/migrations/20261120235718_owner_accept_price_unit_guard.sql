-- 20261120235718 — تأكيد العميل للسعر: الحارس يصبح على الوحدة صاحبة الطلب
-- مُطبَّق على المشروع الحي كـ 20261120235718.
--
-- المرحلة 1/و — تأكيد العميل للسعر: الحارس يصبح على الوحدة صاحبة الطلب
--
-- owner_accept_price: هو المسار المعتمد في التطبيق.
--   * الطلب المسعّر يحمل unit_id مسبقاً (كتبته provider_set_price).
--   * PROVIDER_BUSY = الوحدة لديها طلب مؤكد آخر، لا المؤسسة.
--   * الطلبات القديمة بلا وحدة تحتفظ بفحص المزوّد (توافق للخلف فقط).
--   * إشعار التأكيد يذهب لسواق الوحدة المكلّفة، أو للمالك لو لا يوجد سواق.
--   * إقرار العرض (OFFER_NOT_ACKNOWLEDGED) يبقى كما هو حرفياً.
--
-- owner_confirm_price: مسار قديم (void) بلا فحص ازدحام — يُضاف نفس الحارس
-- حتى لا يبقى طريق جانبي يكسر «طلب مؤكد واحد لكل وحدة».

create or replace function public.owner_accept_price(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_provider  uuid;
  v_service   text;
  v_unit      uuid;
  v_row       public.orders;
  v_needs_ack boolean;
  v_ack_at    timestamptz;
  v_recipient uuid;
begin
  select provider_id, service_type_id, unit_id, owner_offer_consent_at,
         (coalesce(btrim(provider_notes), '') <> ''
          or coalesce(array_length(provider_attachments, 1), 0) > 0)
    into v_provider, v_service, v_unit, v_ack_at, v_needs_ack
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;

  -- إقرار صريح بكلام المزوّد قبل الالتزام بالسعر.
  if v_needs_ack and v_ack_at is null then
    raise exception 'OFFER_NOT_ACKNOWLEDGED: acknowledge the provider notes before accepting';
  end if;

  if v_unit is not null then
    if exists (
      select 1 from public.orders o
       where o.unit_id = v_unit
         and o.status = 'confirmed'
         and o.id <> p_order_id
    ) then
      raise exception 'PROVIDER_BUSY';
    end if;
  else
    if exists (
      select 1 from public.orders o
       where o.provider_id = v_provider
         and o.status = 'confirmed'
         and o.id <> p_order_id
    ) then
      raise exception 'PROVIDER_BUSY';
    end if;
  end if;

  begin
    update public.orders
    set status = 'confirmed', updated_at = now()
    where id = p_order_id and status = 'priced' and car_owner_id = auth.uid()
    returning * into v_row;
  exception when unique_violation then
    -- خسر سباق التأكيد: وحدة أخرى تأكدت أولاً.
    raise exception 'PROVIDER_BUSY';
  end;

  if v_row.id is null then
    raise exception 'NOT_PRICED_OR_NOT_OWNER';
  end if;

  select coalesce(
           (select u.driver_id from public.provider_units u where u.id = v_row.unit_id),
           v_provider
         )
    into v_recipient;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_recipient,
    p_order_id,
    'order_confirmed',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service)
    )
  );

  return v_row;
end;
$$;

create or replace function public.owner_confirm_price(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_order     public.orders%ROWTYPE;
  v_recipient uuid;
begin
  select * into v_order from public.orders where id = p_order_id;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  if auth.uid() is null or v_order.car_owner_id is distinct from auth.uid() then
    raise exception 'NOT_OWNER';
  end if;

  if v_order.status != 'priced' then
    raise exception 'ORDER_NOT_PENDING';
  end if;

  if v_order.unit_id is not null then
    if exists (
      select 1 from public.orders o
       where o.unit_id = v_order.unit_id
         and o.status = 'confirmed'
         and o.id <> p_order_id
    ) then
      raise exception 'PROVIDER_BUSY';
    end if;
  else
    if exists (
      select 1 from public.orders o
       where o.provider_id = v_order.provider_id
         and o.status = 'confirmed'
         and o.id <> p_order_id
    ) then
      raise exception 'PROVIDER_BUSY';
    end if;
  end if;

  update public.orders
     set status = 'confirmed', updated_at = now()
   where id = p_order_id;

  select coalesce(
           (select u.driver_id from public.provider_units u where u.id = v_order.unit_id),
           v_order.provider_id
         )
    into v_recipient;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (v_recipient, p_order_id, 'order_confirmed',
          jsonb_build_object('order_id', p_order_id));
end;
$$;
