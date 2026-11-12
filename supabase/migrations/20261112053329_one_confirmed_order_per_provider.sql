-- =============================================================================
-- One confirmed (active) order per provider — DB-level guard + explicit rejection
--
-- Problem:
--   orders carried a partial unique index on car_owner_id
--   (orders_single_pending_per_owner) but nothing on the provider side, and
--   is_provider_eligible_for_order() never reads `orders`: it only checks
--   is_online, the service array, distance and the 2h logout grace. A provider
--   already confirmed on order A could therefore be requested again and accepted
--   for order B — two owners waiting on one mechanic, with no error anywhere.
--
-- Fix (three coherent layers):
--   1) Physical guard: a partial unique index on orders(provider_id) scoped to
--      status = 'confirmed' makes PostgreSQL itself reject a second concurrent job
--      for the same provider, from ANY client path (app, direct API, script).
--   2) create_order_for_provider() rejects a new request when the target provider
--      is already confirmed on another order (PROVIDER_UNAVAILABLE). The client
--      already maps that code to a clear Arabic/English message.
--   3) owner_accept_price() re-checks the same condition and converts a lost race
--      (unique_violation / 23505) into the same PROVIDER_UNAVAILABLE code, so no
--      raw 23505 ever reaches the owner.
--
-- Deliberate scope:
--   pending and priced are NOT blocked — a request the provider has not accepted
--   yet must not hide him from other owners (launch pool is a handful of providers
--   per district). Only a confirmed job means "busy". provider_set_price() is left
--   unguarded on purpose: the failure surfaces at owner_accept_price() with a clear
--   message and the owner can then reject the price.
--
-- Deferred (product decision): the provider still appears in get_nearest_providers
-- while busy. Whether to hide / rank / badge him there is a separate decision.
-- =============================================================================

create unique index if not exists orders_single_confirmed_per_provider
  on public.orders (provider_id)
  where status = 'confirmed';

create or replace function public.create_order_for_provider(
  p_provider_id      uuid,
  p_service_type_id  text,
  p_vehicle_id       uuid,
  p_latitude         double precision,
  p_longitude        double precision,
  p_notes            text,
  p_auto_cancel      boolean,
  p_address_text     text default null,
  p_currency         text default 'EGP',
  p_attachments      text[] default null
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_owner      uuid := auth.uid();
  v_id         uuid;
  v_url        text;
  v_brand_id   text;
  v_brand_name text;
  v_model_name text;
  v_trim_id    text;
  v_trim_name  text;
  v_color_id   text;
  v_color_name text;
  v_year       integer;
  v_plate      text;
begin
  if v_owner is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if not public.get_my_phone_verified() then
    raise exception 'PHONE_NOT_VERIFIED';
  end if;
  if p_provider_id is null or p_provider_id = v_owner then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;
  if not exists (select 1 from public.providers pr where pr.id = p_provider_id) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;
  if not public.is_provider_eligible_for_order(p_provider_id, p_service_type_id, p_latitude, p_longitude) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;
  -- One job at a time: a provider confirmed on another order cannot take a new one.
  if exists (
    select 1 from public.orders o
     where o.provider_id = p_provider_id
       and o.status = 'confirmed'
  ) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;

  select b.id, b.name_ar, m.name_ar, t.id, t.name_ar,
         v.color_id, c.name_ar, v.model_year,
         nullif(concat_ws(' ', v.plate_letters, v.plate_digits), '')
    into v_brand_id, v_brand_name, v_model_name, v_trim_id, v_trim_name,
         v_color_id, v_color_name, v_year, v_plate
  from public.vehicles v
  join public.vehicle_trims t on t.id = v.trim_id
  join public.vehicle_generations g on g.id = t.generation_id
  join public.vehicle_models m on m.id = g.model_id
  join public.vehicle_brands b on b.id = m.brand_id
  left join public.vehicle_colors c on c.id = v.color_id
  where v.id = p_vehicle_id and v.user_id = v_owner;

  if not found then
    raise exception 'VEHICLE_NOT_FOUND';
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

  insert into public.orders (
    car_owner_id, provider_id, service_type_id, status,
    car_make, car_model, car_year,
    vehicle_id, car_brand_id, car_trim_id, car_trim,
    car_color_id, car_color, car_plate,
    latitude, longitude, address_text, notes,
    owner_phone, currency, auto_cancel, share_phone, attachments
  )
  values (
    v_owner, p_provider_id, p_service_type_id, 'pending',
    v_brand_name, v_model_name, v_year,
    p_vehicle_id, v_brand_id, v_trim_id, v_trim_name,
    v_color_id, v_color_name, v_plate,
    p_latitude, p_longitude, p_address_text, p_notes,
    null, coalesce(p_currency, 'EGP'), p_auto_cancel, false, p_attachments
  )
  returning id into v_id;

  if p_auto_cancel then
    update public.orders
       set respond_deadline = now() + interval '5 minutes'
     where id = v_id;
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    p_provider_id, v_id, 'new_order',
    jsonb_build_object(
      'service_type_id', p_service_type_id,
      'service_name', (select st.name_ar from public.service_types st where st.id = p_service_type_id)
    )
  );

  return v_id;
end;
$function$;

create or replace function public.owner_accept_price(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_provider uuid;
  v_service text;
  v_row public.orders;
begin
  select provider_id, service_type_id into v_provider, v_service
  from public.orders where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;

  -- One job at a time: refuse to confirm a second order on a busy provider.
  if exists (
    select 1 from public.orders o
     where o.provider_id = v_provider
       and o.status = 'confirmed'
       and o.id <> p_order_id
  ) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;

  begin
    update public.orders
    set status = 'confirmed', updated_at = now()
    where id = p_order_id and status = 'priced' and car_owner_id = auth.uid()
    returning * into v_row;
  exception when unique_violation then
    -- Lost the race: another owner confirmed the same provider first.
    raise exception 'PROVIDER_UNAVAILABLE';
  end;

  if v_row.id is null then
    raise exception 'NOT_PRICED_OR_NOT_OWNER';
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_provider,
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
