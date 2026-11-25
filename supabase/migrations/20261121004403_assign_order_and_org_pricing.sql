-- 2026-11-21 — تسعير المؤسسة + إسناد الطلب لوحدة
--
-- 1) provider_set_price يحترم لقطة pricing_mode على الطلب:
--    * 'driver' (الافتراضي): كما هو — سواق الوحدة يسعّر ويحجز الوحدة ذرياً.
--      مالك المؤسسة لا يسعّر بالنيابة إلا في المؤسسة الفردية (وحدته هو).
--    * 'org': مالك المؤسسة وحده يسعّر، والوحدة لا تُحجز (يُسندها لاحقاً).
-- 2) assign_order_to_unit: مالك المؤسسة يسند طلباً (pending/priced/confirmed)
--    لوحدة نشطة فاضية وتصل 'new_order' لسواقها (نفس نوع إشعار الطلب الجديد).
-- مُطبَّق على المشروع الحي كـ 20261121004403.

create or replace function public.provider_set_price(
  p_order_id    uuid,
  p_price       numeric,
  p_notes       text   default null,
  p_eta_minutes integer default null,
  p_attachments text[] default null
)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_provider uuid;
  v_owner    uuid;
  v_service  text;
  v_status   public.order_status;
  v_pricing  text;
  v_assigned uuid;
  v_org_type text;
  v_row      public.orders;
  v_url      text;
  v_unit     uuid;
begin
  if auth.uid() is null then
    raise exception 'NOT_PROVIDER';
  end if;

  select provider_id, car_owner_id, service_type_id, status,
         coalesce(pricing_mode, 'driver'), unit_id
    into v_provider, v_owner, v_service, v_status, v_pricing, v_assigned
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;

  if v_pricing = 'org' then
    if auth.uid() <> v_provider then
      raise exception 'NOT_PROVIDER';
    end if;
    v_unit := v_assigned;
  else
    select coalesce(org_type, 'individual') into v_org_type
      from public.providers where id = v_provider;

    select u.id into v_unit
      from public.provider_units u
     where u.provider_id = v_provider
       and u.status = 'active'
       and u.driver_id = auth.uid()
     order by u.created_at
     limit 1;

    if v_unit is null and auth.uid() = v_provider and v_org_type = 'individual' then
      select u.id into v_unit
        from public.provider_units u
       where u.provider_id = v_provider
         and u.status = 'active'
       order by u.created_at
       limit 1;
    end if;

    if v_unit is null then
      raise exception 'NOT_PROVIDER';
    end if;
    if v_assigned is not null and v_assigned <> v_unit then
      raise exception 'ORDER_TAKEN';
    end if;
  end if;

  if v_status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING';
  end if;
  if p_price is null or p_price <= 0 then
    raise exception 'INVALID_PRICE';
  end if;

  if coalesce(array_length(p_attachments, 1), 0) > 10 then
    raise exception 'TOO_MANY_ATTACHMENTS';
  end if;

  if p_attachments is not null then
    foreach v_url in array p_attachments loop
      if not public.is_valid_order_attachment(v_url, v_owner) then
        raise exception 'INVALID_ATTACHMENT_URL';
      end if;
    end loop;
  end if;

  update public.orders
     set status = 'priced',
         unit_id = case when v_pricing = 'org' then unit_id else v_unit end,
         offered_price = p_price,
         provider_notes = p_notes,
         eta_minutes = p_eta_minutes,
         provider_attachments = p_attachments,
         updated_at = now()
   where id = p_order_id
     and status = 'pending'
     and unit_id is not distinct from v_assigned
  returning * into v_row;

  if v_row.id is null then
    raise exception 'ORDER_TAKEN';
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'price_offer',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service),
      'price', p_price,
      'provider_notes', p_notes,
      'eta_minutes', p_eta_minutes,
      'attachments', coalesce(p_attachments, '{}')
    )
  );

  return v_row;
end;
$function$;

create or replace function public.assign_order_to_unit(
  p_order_id uuid,
  p_unit_id  uuid
)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_order   public.orders;
  v_unit    public.provider_units;
  v_row     public.orders;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.provider_id is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_order.status not in ('pending', 'priced', 'confirmed') then
    raise exception 'ORDER_NOT_ASSIGNABLE';
  end if;
  if v_order.unit_id is not null and v_order.unit_id <> p_unit_id then
    raise exception 'ORDER_TAKEN';
  end if;

  select * into v_unit from public.provider_units
   where id = p_unit_id and provider_id = auth.uid();
  if v_unit.id is null then
    raise exception 'UNIT_NOT_FOUND';
  end if;
  if v_unit.status <> 'active' then
    raise exception 'UNIT_NOT_ACTIVE';
  end if;
  if v_unit.driver_id is null then
    raise exception 'UNIT_NO_DRIVER';
  end if;
  if exists (
    select 1 from public.orders o
     where o.unit_id = v_unit.id and o.status = 'confirmed' and o.id <> p_order_id
  ) then
    raise exception 'UNIT_BUSY';
  end if;

  begin
    update public.orders
       set unit_id = p_unit_id, updated_at = now()
     where id = p_order_id
       and unit_id is not distinct from v_order.unit_id
       and status in ('pending', 'priced', 'confirmed')
    returning * into v_row;
  exception when unique_violation then
    raise exception 'UNIT_BUSY';
  end;

  if v_row.id is null then
    raise exception 'ORDER_TAKEN';
  end if;

  if v_unit.driver_id <> auth.uid() then
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_unit.driver_id, p_order_id, 'new_order',
      jsonb_build_object(
        'service_type_id', v_row.service_type_id,
        'service_name', (select name_ar from public.service_types st where st.id = v_row.service_type_id)
      )
    );
  end if;

  return v_row;
end;
$function$;
