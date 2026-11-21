-- 20261120235704 — إنشاء الطلب: القفل على مستوى الوحدة، والإشعار حسب وضع المؤسسة
-- مُطبَّق على المشروع الحي كـ 20261120235704.
--
-- المرحلة 1/هـ — إنشاء الطلب: القفل على مستوى الوحدة، والإشعار حسب وضع المؤسسة
--
-- التوقيع ثابت للعميل. التغيير الداخلي:
--   * PROVIDER_BUSY يعني «لا توجد وحدة نشطة فاضلة» لا «الحساب مشغول».
--   * لقطة dispatch_mode / pricing_mode من إعدادات المؤسسة على الطلب.
--   * يدوي: الإشعار لمالك المؤسسة. بث: إشعار لكل سواق وحدة نشطة (بلا تكرار)،
--     وللمالك فقط إن لم يكن هناك سواقون مسجلون.
--
-- المحفوظ كما هو حرفياً: سقف طلبين نشطين لكل عميل مع القفل الاستشاري، وكل
-- فحوص الأهلية والمركبة والمرفقات.
--
-- المزوّد الفردي: وحدته الوحيدة سواقها هو نفسه → إشعار واحد كما اليوم تماماً.

create or replace function public.create_order_for_provider(
  p_provider_id      uuid,
  p_service_type_id  text,
  p_vehicle_id       uuid,
  p_latitude         double precision,
  p_longitude        double precision,
  p_notes            text,
  p_auto_cancel      boolean,
  p_address_text     text   default null,
  p_currency         text   default 'EGP',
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
  v_dispatch   text;
  v_pricing    text;
  v_has_free   boolean;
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
  if not public.is_provider_eligible_for_order(
           p_provider_id, p_service_type_id, p_latitude, p_longitude
         ) then
    raise exception 'PROVIDER_UNAVAILABLE';
  end if;

  -- القفل على مستوى الوحدة: تكفي وحدة نشطة واحدة بلا طلب مؤكد.
  select exists (
    select 1
      from public.provider_units u
     where u.provider_id = p_provider_id
       and u.status = 'active'
       and not exists (
         select 1 from public.orders o
          where o.unit_id = u.id and o.status = 'confirmed'
       )
  ) into v_has_free;
  if not coalesce(v_has_free, false) then
    raise exception 'PROVIDER_BUSY';
  end if;

  select dispatch_mode, pricing_mode
    into v_dispatch, v_pricing
  from public.providers
  where id = p_provider_id;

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
    owner_phone, currency, auto_cancel, share_phone, attachments,
    dispatch_mode, pricing_mode
  )
  values (
    v_owner, p_provider_id, p_service_type_id, 'pending',
    v_brand_name, v_model_name, v_year,
    p_vehicle_id, v_brand_id, v_trim_id, v_trim_name,
    v_color_id, v_color_name, v_plate,
    p_latitude, p_longitude, p_address_text, p_notes,
    null, coalesce(p_currency, 'EGP'), p_auto_cancel, false, p_attachments,
    v_dispatch, v_pricing
  )
  returning id into v_id;

  if p_auto_cancel then
    update public.orders
       set respond_deadline = now() + interval '5 minutes'
     where id = v_id;
  end if;

  if coalesce(v_dispatch, 'broadcast') = 'manual' then
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      p_provider_id, v_id, 'new_order',
      jsonb_build_object(
        'service_type_id', p_service_type_id,
        'service_name', (select st.name_ar from public.service_types st where st.id = p_service_type_id)
      )
    );
  else
    insert into public.notifications (user_id, order_id, type, metadata)
    select distinct u.driver_id, v_id, 'new_order',
           jsonb_build_object(
             'service_type_id', p_service_type_id,
             'service_name', (select st.name_ar from public.service_types st where st.id = p_service_type_id)
           )
      from public.provider_units u
     where u.provider_id = p_provider_id
       and u.status = 'active'
       and u.driver_id is not null;

    if not found then
      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        p_provider_id, v_id, 'new_order',
        jsonb_build_object(
          'service_type_id', p_service_type_id,
          'service_name', (select st.name_ar from public.service_types st where st.id = p_service_type_id)
        )
      );
    end if;
  end if;

  return v_id;
end;
$function$;
