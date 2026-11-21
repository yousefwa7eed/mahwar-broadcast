-- 20261120235650 — provider_set_price يملك الطلب للوحدة التي سعّرته
-- مُطبَّق على المشروع الحي كـ 20261120235650.
--
-- المرحلة 1/د — provider_set_price يملك الطلب للوحدة التي سعّرته
--
-- التوقيع ثابت للعميل. التغيير الداخلي فقط:
--   * من يحق له التسعير: سواق الوحدة النشطة التابعة لنفس المؤسسة، أو مالك
--     المؤسسة (للحالات الفردية/التسعير باسم المؤسسة).
--   * أول وحدة تسعّر تُكتب في orders.unit_id (قفل ذري عبر UPDATE شرطي)، وأي
--     وحدة أخرى تحاول بعده تُرفض بكود ORDER_TAKEN بدل أن تدهس السعر.
--
-- في المرحلة 1 كل مؤسسة عندها وحدة واحدة، فالسلوك مطابق تماماً للسابق،
-- لكن القفل صار جاهزاً لتعدد الوحدات.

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
  v_row      public.orders;
  v_url      text;
  v_unit     uuid;
begin
  select provider_id, car_owner_id, service_type_id, status
    into v_provider, v_owner, v_service, v_status
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;

  -- الوحدة التي يمثلها المتصل: سواق الوحدة النشطة أولاً.
  select u.id into v_unit
    from public.provider_units u
   where u.provider_id = v_provider
     and u.status = 'active'
     and u.driver_id = auth.uid()
   order by u.created_at
   limit 1;

  -- مالك المؤسسة: التسعير باسم أول وحدة نشطة (فردي = وحدته الوحيدة).
  if v_unit is null and auth.uid() = v_provider then
    select u.id into v_unit
      from public.provider_units u
     where u.provider_id = v_provider
       and u.status = 'active'
     order by u.created_at
     limit 1;
  end if;

  if auth.uid() is null or v_unit is null then
    raise exception 'NOT_PROVIDER';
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

  -- قفل الوحدة ذرياً: لا تُكتب وحدة أخرى بعد الأولى.
  update public.orders
     set status = 'priced',
         unit_id = v_unit,
         offered_price = p_price,
         provider_notes = p_notes,
         eta_minutes = p_eta_minutes,
         provider_attachments = p_attachments,
         updated_at = now()
   where id = p_order_id
     and status = 'pending'
     and (unit_id is null or unit_id = v_unit)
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
