-- 20261120235734 — SOS والتواصل: الهوية تصبح هوية الوحدة لا هوية الحساب
-- مُطبَّق على المشروع الحي كـ 20261120235734.
--
-- المرحلة 1/ز — SOS والتواصل: الهوية تصبح هوية الوحدة لا هوية الحساب
--
-- 1) sos_accept / sos_decline: العرض يصل للمؤسسة (provider_id)، لكن من يقبل
--    هو سواق وحدة نشطة داخلها أو مالكها. عند القبول نثبّت unit_id على الطلب
--    كي يصبح حارس «طلب مؤكد واحد» على الوحدة، وفي مسار الخسارة (unique_violation)
--    ننظّف الوحدة أيضاً قبل ترحيل العرض.
-- 2) get_order_contact: الهاتف يُفكّ بعد التأكيد فقط (لا تغيير في القاعدة)
--    ولمن يملك الطلب فعلاً: مالك المؤسسة القديم، أو سواق الوحدة المكلّفة.
--
-- بالنسبة للمزوّد الفردي (وحدة واحدة driver_id = provider.id) السلوك مطابق
-- تماماً لما قبل التعديل.

create or replace function public.sos_accept(p_order_id uuid, p_eta_minutes integer default null)
returns public.orders
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_row      public.orders;
  v_owner    uuid;
  v_service  text;
  v_unit     uuid;
  v_org      uuid;
  v_unit_org uuid;
begin
  select * into v_row
  from public.orders
  where id = p_order_id
  for update;

  if v_row.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if not v_row.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;
  if auth.uid() is null then
    raise exception 'NOT_PROVIDER';
  end if;

  -- وحدة القابل: سواق نشط أولاً، ثم مالك المؤسسة بالنيابة عن أول وحدة نشطة.
  select u.id, u.provider_id
    into v_unit, v_unit_org
  from public.provider_units u
  where u.driver_id = auth.uid()
    and u.status = 'active'
  order by u.created_at
  limit 1;

  if v_unit is null then
    select u.id, u.provider_id
      into v_unit, v_unit_org
    from public.provider_units u
    where u.provider_id = auth.uid()
      and u.status = 'active'
    order by u.created_at
    limit 1;
  end if;

  if v_unit is null then
    raise exception 'NOT_PROVIDER';
  end if;

  -- العرض يجب أن يكون على مؤسسة القابل نفسها.
  if v_row.provider_id is distinct from v_unit_org then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_row.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING';
  end if;
  if p_eta_minutes is not null and (p_eta_minutes < 1 or p_eta_minutes > 180) then
    raise exception 'INVALID_ETA';
  end if;
  if v_row.respond_deadline is not null and v_row.respond_deadline <= now() then
    raise exception 'SOS_OFFER_EXPIRED';
  end if;

  v_owner := v_row.car_owner_id;
  v_service := v_row.service_type_id;
  v_org := v_row.provider_id;

  begin
    update public.orders
       set status = 'confirmed',
           unit_id = v_unit,
           eta_minutes = p_eta_minutes,
           respond_deadline = null,
           updated_at = now()
     where id = p_order_id
     returning * into v_row;
  exception when unique_violation then
    -- وحدة أخرى (داخل المؤسسة أو غيرها) تأكدت أولاً: نعيد العرض للدوران.
    update public.sos_dispatches
       set outcome = 'failed',
           responded_at = now()
     where order_id = p_order_id
       and provider_id = v_org
       and outcome = 'pending';

    update public.orders
       set provider_id = null,
           unit_id = null,
           respond_deadline = now(),
           updated_at = now()
     where id = p_order_id;

    perform public._sos_advance(p_order_id);

    select * into v_row from public.orders where id = p_order_id;
    return v_row;
  end;

  update public.sos_dispatches
     set outcome = 'accepted',
         responded_at = now(),
         phone_released_at = now()
   where order_id = p_order_id
     and provider_id = v_org
     and outcome = 'pending';

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'sos_accepted',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select st.name_ar from public.service_types st where st.id = v_service),
      'eta_minutes', p_eta_minutes,
      'provider_id', v_org
    )
  );

  return v_row;
end;
$function$;

create or replace function public.sos_decline(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_order    public.orders;
  v_unit_org uuid;
begin
  select * into v_order
  from public.orders
  where id = p_order_id
  for update;

  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if not v_order.is_sos then
    raise exception 'NOT_SOS_ORDER';
  end if;
  if auth.uid() is null then
    raise exception 'NOT_PROVIDER';
  end if;

  if v_order.provider_id is distinct from auth.uid() then
    select u.provider_id
      into v_unit_org
    from public.provider_units u
    where u.driver_id = auth.uid()
      and u.status = 'active'
    order by u.created_at
    limit 1;

    if v_unit_org is null or v_order.provider_id is distinct from v_unit_org then
      raise exception 'NOT_PROVIDER';
    end if;
  end if;

  if v_order.status <> 'pending' then
    raise exception 'ORDER_NOT_PENDING';
  end if;

  update public.sos_dispatches
     set outcome = 'declined',
         responded_at = now()
   where order_id = p_order_id
     and provider_id = v_order.provider_id
     and outcome = 'pending';

  update public.orders
     set provider_id = null,
         respond_deadline = now(),
         updated_at = now()
   where id = p_order_id;

  perform public._sos_advance(p_order_id);
end;
$function$;

-- هاتف العميل: بعد التأكيد فقط، ولمالك الطلب من جهة المزوّد أو سواق وحدته.
create or replace function public.get_order_contact(p_order_id uuid)
returns text
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_provider_id uuid;
  v_owner_id    uuid;
  v_status      text;
  v_unit_id     uuid;
  v_phone       text;
begin
  if auth.uid() is null then
    return null;
  end if;

  select o.provider_id, o.car_owner_id, o.status, o.unit_id
    into v_provider_id, v_owner_id, v_status, v_unit_id
  from public.orders o
  where o.id = p_order_id;

  if not found then
    return null;
  end if;
  if v_status <> 'confirmed' then
    return null;
  end if;
  if v_provider_id is null then
    return null;
  end if;

  if v_provider_id <> auth.uid() then
    if v_unit_id is null or not exists (
      select 1
      from public.provider_units u
      where u.id = v_unit_id
        and u.driver_id = auth.uid()
        and u.status = 'active'
    ) then
      return null;
    end if;
  end if;

  select p.phone_number
    into v_phone
  from public.profiles p
  where p.id = v_owner_id;

  return v_phone;
end;
$function$;
