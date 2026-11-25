-- 2026-11-21 — RPCs إدارة المؤسسة (الإعدادات + الوحدات)
--
-- كل الدوال SECURITY DEFINER ومملوكة لـ postgres، والوصول للجداول
-- provider_* ممنوع مباشرةً (FORCE RLS + صفر policies + سحب الصلاحيات).
--
-- * get_my_org / update_org_settings: بيانات المؤسسة ووضعي التوزيع والتسعير.
-- * list/create/update/delete وحدة + إسناد/إزالة سواق + تخصصاتها.
-- * create للمؤسسة الفردية يفرض السواق = صاحب الحساب ويمنع وحدة ثانية.
-- * regenerate_org_code يجدّد كود الانضمام (بدون أثر على السواقين الحاليين).
-- مُطبَّق على المشروع الحي كـ 20261121004142 (وأصلح علم الاتصال في 20261121004159).

create or replace function public.get_my_org()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org public.providers;
begin
  if auth.uid() is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then
    raise exception 'NOT_PROVIDER';
  end if;

  return jsonb_build_object(
    'id', v_org.id,
    'workshop_name', v_org.workshop_name,
    'address', v_org.address,
    'latitude', v_org.latitude,
    'longitude', v_org.longitude,
    'org_type', coalesce(v_org.org_type, 'individual'),
    'org_code', v_org.org_code,
    'commercial_reg_no', v_org.commercial_reg_no,
    'dispatch_mode', coalesce(v_org.dispatch_mode, 'broadcast'),
    'pricing_mode', coalesce(v_org.pricing_mode, 'driver'),
    'support_scope', v_org.support_scope,
    'is_online', v_org.is_online,
    'units_total', (select count(*) from public.provider_units u where u.provider_id = v_org.id),
    'units_active', (select count(*) from public.provider_units u where u.provider_id = v_org.id and u.status = 'active'),
    'units_available', (
      select count(*) from public.provider_units u
       where u.provider_id = v_org.id and u.status = 'active'
         and not exists (select 1 from public.orders o where o.unit_id = u.id and o.status = 'confirmed')
    ),
    'pending_requests', (select count(*) from public.provider_join_requests r where r.provider_id = v_org.id and r.status = 'pending'),
    'services', (
      select coalesce(jsonb_agg(ps.service_type_id order by ps.service_type_id), '[]'::jsonb)
        from public.provider_specializations ps where ps.provider_id = v_org.id
    )
  );
end;
$function$;

create or replace function public.update_org_settings(
  p_dispatch_mode    text default null,
  p_pricing_mode     text default null,
  p_workshop_name    text default null,
  p_address          text default null,
  p_commercial_reg_no text default null,
  p_support_scope    text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org public.providers;
  v_scope public.support_scope;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then raise exception 'NOT_PROVIDER'; end if;

  if p_dispatch_mode is not null and p_dispatch_mode not in ('manual', 'broadcast') then
    raise exception 'INVALID_DISPATCH_MODE';
  end if;
  if p_pricing_mode is not null and p_pricing_mode not in ('driver', 'org') then
    raise exception 'INVALID_PRICING_MODE';
  end if;
  if p_workshop_name is not null and btrim(p_workshop_name) = '' then
    raise exception 'INVALID_ORG_NAME';
  end if;
  if p_address is not null and btrim(p_address) = '' then
    raise exception 'INVALID_ORG_ADDRESS';
  end if;
  if p_commercial_reg_no is not null and btrim(p_commercial_reg_no) = '' then
    raise exception 'INVALID_COMMERCIAL_REG';
  end if;

  v_scope := v_org.support_scope;
  if p_support_scope is not null then
    v_scope := case lower(p_support_scope)
      when 'both' then 'both'::public.support_scope
      when 'emergency' then 'emergency'::public.support_scope
      when 'roadside' then 'emergency'::public.support_scope
      when 'on_site' then 'on_site'::public.support_scope
      else null
    end;
    if v_scope is null then raise exception 'INVALID_SUPPORT_SCOPE'; end if;
  end if;

  update public.providers
     set dispatch_mode = coalesce(p_dispatch_mode, dispatch_mode),
         pricing_mode = coalesce(p_pricing_mode, pricing_mode),
         workshop_name = coalesce(nullif(btrim(p_workshop_name), ''), workshop_name),
         address = coalesce(nullif(btrim(p_address), ''), address),
         commercial_reg_no = case
           when org_type = 'company' then coalesce(nullif(btrim(p_commercial_reg_no), ''), commercial_reg_no)
           else null
         end,
         support_scope = v_scope
   where id = v_org.id;

  return public.get_my_org();
end;
$function$;

create or replace function public.list_org_units()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if not exists (select 1 from public.providers where id = auth.uid()) then
    raise exception 'NOT_PROVIDER';
  end if;

  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', u.id,
      'label', u.label,
      'status', u.status,
      'make', u.make,
      'model', u.model,
      'year', u.year,
      'plate_number', u.plate_number,
      'color', u.color,
      'is_online', u.is_online,
      'latitude', u.latitude,
      'longitude', u.longitude,
      'location_updated_at', u.location_updated_at,
      'driver_id', u.driver_id,
      'driver_name', pf.full_name,
      'driver_phone', pf.phone_number,
      'is_busy', exists (
        select 1 from public.orders o where o.unit_id = u.id and o.status = 'confirmed'
      ),
      'specializations', (
        select coalesce(jsonb_agg(s.service_type_id order by s.service_type_id), '[]'::jsonb)
          from public.provider_unit_specializations s where s.unit_id = u.id
      )
    ) order by u.created_at)
    from public.provider_units u
    left join public.profiles pf on pf.id = u.driver_id
    where u.provider_id = auth.uid()
  ), '[]'::jsonb);
end;
$function$;

create or replace function public.create_org_unit(
  p_label            text default null,
  p_make             text default null,
  p_model            text default null,
  p_year             integer default null,
  p_plate_number     text default null,
  p_color            text default null,
  p_service_type_ids text[] default null,
  p_driver_id        uuid default null
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org_type text;
  v_driver   uuid;
  v_unit     uuid;
  v_status   text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  select coalesce(org_type, 'individual') into v_org_type
    from public.providers where id = auth.uid();
  if v_org_type is null then raise exception 'NOT_PROVIDER'; end if;

  if p_service_type_ids is not null and exists (
    select 1 from unnest(p_service_type_ids) s
     where not exists (select 1 from public.service_types st where st.id = s)
  ) then
    raise exception 'INVALID_SPECIALIZATION';
  end if;

  if v_org_type = 'individual' then
    if exists (select 1 from public.provider_units u where u.provider_id = auth.uid()) then
      raise exception 'UNIT_EXISTS';
    end if;
    v_driver := auth.uid();
  else
    v_driver := p_driver_id;
  end if;

  if v_driver is not null then
    if not exists (
      select 1 from public.profiles pf
       where pf.id = v_driver and pf.role = 'driver'::public.user_role and pf.frozen_at is null
    ) then
      raise exception 'INVALID_DRIVER';
    end if;
    if exists (
      select 1 from public.provider_units u
       where u.driver_id = v_driver and u.status in ('active', 'pending_join')
    ) then
      raise exception 'DRIVER_BUSY';
    end if;
  end if;

  v_status := case when v_driver is null then 'vacant' else 'active' end;

  insert into public.provider_units (
    provider_id, driver_id, status, label,
    make, model, year, plate_number, color,
    is_online, latitude, longitude, location_accuracy, location_updated_at
  )
  select auth.uid(), v_driver, v_status, nullif(btrim(p_label), ''),
         nullif(btrim(p_make), ''), nullif(btrim(p_model), ''), p_year,
         nullif(btrim(p_plate_number), ''), nullif(btrim(p_color), ''),
         (p.id)::boolean and coalesce(p.is_online, false),
         p.latitude, p.longitude, p.location_accuracy, p.location_updated_at
    from public.providers p
   where p.id = auth.uid()
  returning id into v_unit;

  if p_service_type_ids is null then
    insert into public.provider_unit_specializations (unit_id, service_type_id)
    select v_unit, ps.service_type_id
      from public.provider_specializations ps
     where ps.provider_id = auth.uid()
    on conflict do nothing;
  else
    insert into public.provider_unit_specializations (unit_id, service_type_id)
    select distinct v_unit, s from unnest(p_service_type_ids) s where s is not null
    on conflict do nothing;
  end if;

  if v_driver is not null and v_driver <> auth.uid() then
    update public.provider_join_requests
       set status = 'approved', decided_at = now(), decided_by = auth.uid()
     where provider_id = auth.uid() and driver_id = v_driver and status = 'pending';

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_driver, null, 'unit_assigned',
      jsonb_build_object(
        'provider_id', auth.uid(),
        'workshop_name', (select workshop_name from public.providers where id = auth.uid()),
        'unit_label', (select label from public.provider_units where id = v_unit)
      )
    );
  end if;

  return v_unit;
end;
$function$;

create or replace function public.update_org_unit(
  p_unit_id      uuid,
  p_label        text default null,
  p_make         text default null,
  p_model        text default null,
  p_year         integer default null,
  p_plate_number text default null,
  p_color        text default null,
  p_status       text default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit public.provider_units;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_unit from public.provider_units where id = p_unit_id and provider_id = auth.uid();
  if v_unit.id is null then raise exception 'UNIT_NOT_FOUND'; end if;

  if p_status is not null and p_status not in ('active', 'paused') then
    raise exception 'INVALID_UNIT_STATUS';
  end if;
  if p_status = 'active' and v_unit.driver_id is null then
    raise exception 'UNIT_NO_DRIVER';
  end if;
  if p_status = 'paused' and exists (
    select 1 from public.orders o where o.unit_id = v_unit.id and o.status = 'confirmed'
  ) then
    raise exception 'UNIT_BUSY';
  end if;

  update public.provider_units
     set label = coalesce(nullif(btrim(p_label), ''), label),
         make = coalesce(nullif(btrim(p_make), ''), make),
         model = coalesce(nullif(btrim(p_model), ''), model),
         year = coalesce(p_year, year),
         plate_number = coalesce(nullif(btrim(p_plate_number), ''), plate_number),
         color = coalesce(nullif(btrim(p_color), ''), color),
         status = coalesce(p_status, status),
         is_online = case when p_status = 'paused' then false else is_online end,
         logged_out_at = case when p_status = 'paused' then now() else logged_out_at end,
         updated_at = now()
   where id = v_unit.id;
end;
$function$;

create or replace function public.set_org_unit_specializations(
  p_unit_id uuid,
  p_service_type_ids text[]
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if not exists (
    select 1 from public.provider_units u where u.id = p_unit_id and u.provider_id = auth.uid()
  ) then
    raise exception 'UNIT_NOT_FOUND';
  end if;
  if p_service_type_ids is not null and exists (
    select 1 from unnest(p_service_type_ids) s
     where not exists (select 1 from public.service_types st where st.id = s)
  ) then
    raise exception 'INVALID_SPECIALIZATION';
  end if;

  delete from public.provider_unit_specializations where unit_id = p_unit_id;

  insert into public.provider_unit_specializations (unit_id, service_type_id)
  select distinct p_unit_id, s
    from unnest(coalesce(p_service_type_ids, '{}'::text[])) s
   where s is not null
  on conflict do nothing;
end;
$function$;

create or replace function public.remove_unit_driver(p_unit_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit public.provider_units;
  v_org_name text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_unit from public.provider_units where id = p_unit_id and provider_id = auth.uid();
  if v_unit.id is null then raise exception 'UNIT_NOT_FOUND'; end if;
  if v_unit.driver_id is null then
    return;
  end if;
  if v_unit.driver_id = auth.uid() then
    raise exception 'CANNOT_REMOVE_OWNER';
  end if;
  if exists (
    select 1 from public.orders o where o.unit_id = v_unit.id and o.status = 'confirmed'
  ) then
    raise exception 'UNIT_BUSY';
  end if;

  select workshop_name into v_org_name from public.providers where id = auth.uid();

  update public.provider_units
     set driver_id = null,
         status = 'vacant',
         is_online = false,
         latitude = null,
         longitude = null,
         location_accuracy = null,
         location_updated_at = null,
         logged_out_at = now(),
         updated_at = now()
   where id = v_unit.id;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_unit.driver_id, null, 'removed_from_org',
    jsonb_build_object('provider_id', auth.uid(), 'workshop_name', v_org_name)
  );
end;
$function$;

create or replace function public.delete_org_unit(p_unit_id uuid)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit public.provider_units;
  v_org_name text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_unit from public.provider_units where id = p_unit_id and provider_id = auth.uid();
  if v_unit.id is null then raise exception 'UNIT_NOT_FOUND'; end if;
  if exists (
    select 1 from public.orders o where o.unit_id = v_unit.id and o.status = 'confirmed'
  ) then
    raise exception 'UNIT_BUSY';
  end if;

  if v_unit.driver_id is not null and v_unit.driver_id <> auth.uid() then
    select workshop_name into v_org_name from public.providers where id = auth.uid();
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_unit.driver_id, null, 'removed_from_org',
      jsonb_build_object('provider_id', auth.uid(), 'workshop_name', v_org_name)
    );
  end if;

  delete from public.provider_units where id = v_unit.id;
end;
$function$;

create or replace function public.regenerate_org_code()
returns text
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_code text;
  v_try  integer := 0;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if not exists (select 1 from public.providers where id = auth.uid()) then
    raise exception 'NOT_PROVIDER';
  end if;

  loop
    v_try := v_try + 1;
    v_code := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));
    exit when not exists (select 1 from public.providers p where p.org_code = v_code);
    if v_try >= 20 then
      raise exception 'ORG_CODE_GENERATION_FAILED';
    end if;
  end loop;

  update public.providers set org_code = v_code where id = auth.uid();
  return v_code;
end;
$function$;
