-- سقف طلبين نشطين لكل عميل (pending/priced/confirmed)، ويشمل نداء النجدة.
-- قبل كده كان create_order_for_provider بلا أي سقف على طلبات العميل،
-- وrequest_sos يمنع أي طلب لو فيه طلب نشط واحد فقط.
--
-- السباق: نقرتان متزامنتان كانتا ممكن تعدّيا السقف (كل واحدة ترى
-- count=1). قفل استشاري على هوية العميل داخل المعاملة يجعل العدّ
-- والإنشاء متسلسلين، ونفس المفتاح في الدالتين حتى لا يتجاوز
-- طلب عادي + نداء نجدة متزامنين السقف.
--
-- applied to live project trgesfzojaoirutkkfcs as 20261113155456.

create or replace function public.create_order_for_provider(
  p_provider_id uuid,
  p_service_type_id text,
  p_vehicle_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_notes text,
  p_auto_cancel boolean,
  p_address_text text default null,
  p_currency text default 'EGP',
  p_attachments text[] default null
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

  -- سقف طلبين نشطين، مع قفل ذرّي على هوية العميل ضد النقر المزدوج.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('owner_active_orders:' || v_owner::text, 0)
  );
  if (
    select count(*) from public.orders o
     where o.car_owner_id = v_owner
       and o.status in ('pending'::public.order_status,
                        'priced'::public.order_status,
                        'confirmed'::public.order_status)
  ) >= 2 then
    raise exception 'ACTIVE_ORDER_LIMIT';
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
    raise exception 'PROVIDER_BUSY';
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

create or replace function public.request_sos(
  p_latitude double precision,
  p_longitude double precision,
  p_problem text default null,
  p_address_text text default null,
  p_vehicle_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_owner       uuid := auth.uid();
  v_role        public.user_role;
  v_vehicle     uuid;
  v_brand_id    text;
  v_brand_name  text;
  v_model_name  text;
  v_trim_id     text;
  v_trim_name   text;
  v_color_id    text;
  v_color_name  text;
  v_year        integer;
  v_plate       text;
  v_service     text;
  v_problem     text := nullif(btrim(coalesce(p_problem, '')), '');
  v_pick        record;
  v_expires     timestamptz;
  v_id          uuid;
begin
  if v_owner is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select p.role into v_role from public.profiles p where p.id = v_owner;
  if v_role is distinct from 'car_owner'::public.user_role then
    raise exception 'NOT_OWNER';
  end if;

  if not public.get_my_phone_verified() then
    raise exception 'PHONE_NOT_VERIFIED';
  end if;

  if p_latitude is null or p_latitude < -90 or p_latitude > 90 then
    raise exception 'INVALID_LATITUDE';
  end if;
  if p_longitude is null or p_longitude < -180 or p_longitude > 180 then
    raise exception 'INVALID_LONGITUDE';
  end if;

  -- سقف طلبين نشطين (يشمل النجدة)، بنفس القفل الذرّي المستخدم في
  -- create_order_for_provider حتى لا يتجاوزهما طلبان متزامنان.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('owner_active_orders:' || v_owner::text, 0)
  );
  if (
    select count(*) from public.orders o
     where o.car_owner_id = v_owner
       and o.status in ('pending'::public.order_status,
                        'priced'::public.order_status,
                        'confirmed'::public.order_status)
  ) >= 2 then
    raise exception 'ACTIVE_ORDER_LIMIT';
  end if;

  select st.name_ar into v_service
  from public.service_types st
  where st.id = 'crane';

  if v_service is null then
    raise exception 'SERVICE_UNAVAILABLE';
  end if;

  v_vehicle := p_vehicle_id;
  if v_vehicle is null then
    select v.id into v_vehicle
    from public.vehicles v
    where v.user_id = v_owner
    order by v.is_default desc, v.created_at asc
    limit 1;
  end if;
  if v_vehicle is null then
    raise exception 'VEHICLE_NOT_FOUND';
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
  where v.id = v_vehicle and v.user_id = v_owner;

  if not found then
    raise exception 'VEHICLE_NOT_FOUND';
  end if;

  select * into v_pick
  from public._sos_pick_provider(p_latitude, p_longitude, 'crane', '{}'::uuid[])
  limit 1;

  if v_pick.provider_id is null then
    raise exception 'SOS_NO_PROVIDERS';
  end if;

  v_expires := now() + interval '120 seconds';

  insert into public.orders (
    car_owner_id, provider_id, service_type_id, status,
    car_make, car_model, car_year,
    vehicle_id, car_brand_id, car_trim_id, car_trim,
    car_color_id, car_color, car_plate,
    latitude, longitude, address_text, notes,
    owner_phone, currency, auto_cancel, share_phone, attachments,
    is_sos, sos_consent_at
  ) values (
    v_owner, v_pick.provider_id, 'crane', 'pending',
    v_brand_name, v_model_name, v_year,
    v_vehicle, v_brand_id, v_trim_id, v_trim_name,
    v_color_id, v_color_name, v_plate,
    p_latitude, p_longitude,
    nullif(btrim(coalesce(p_address_text, '')), ''), v_problem,
    null, 'EGP', true, false, null,
    true, now()
  )
  returning id into v_id;

  update public.orders
     set respond_deadline = v_expires
   where id = v_id;

  insert into public.sos_dispatches (
    order_id, attempt, provider_id, score, score_breakdown, expires_at
  ) values (
    v_id, 1, v_pick.provider_id, v_pick.score, v_pick.breakdown, v_expires
  );

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_pick.provider_id,
    v_id,
    'sos_request',
    jsonb_build_object(
      'service_type_id', 'crane',
      'service_name', v_service,
      'problem', v_problem,
      'distance_meters', v_pick.distance_meters,
      'expires_at', v_expires,
      'attempt', 1
    )
  );

  return public.sos_status(v_id);
end;
$function$;
