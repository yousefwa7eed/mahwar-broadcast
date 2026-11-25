-- 2026-11-21 — RPCs السواق: البحث عن مؤسسة، طلب الانضمام، البيت، الحيوية
--
-- دورة الانضمام:
--   create_join_request(org_code) → طلب pending عند المؤسسة
--   المؤسسة: list_org_join_requests / decide_org_join_request
--             (قبول على وحدة فاضية أو وحدة جديدة، أو رفض)
--   السواق: get_my_driver_home يعرض الوحدة/الطلب، وleave_org ينسحب.
--
-- المؤسسة الفردية لا تقبل انضماماً: وحدتها الواحدة يملكها صاحب الحساب.
-- كل الدوال SECURITY DEFINER؛ provider_units / join_requests مغلقة مباشرةً.
-- مُطبَّق على المشروع الحي كـ 20261121004320.

create or replace function public.lookup_org_by_code(p_code text)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_code text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  v_code := upper(btrim(coalesce(p_code, '')));
  if v_code = '' then return null; end if;

  return (
    select jsonb_build_object(
      'provider_id', p.id,
      'workshop_name', p.workshop_name,
      'org_type', coalesce(p.org_type, 'individual'),
      'address', p.address,
      'is_online', p.is_online,
      'units_active', (
        select count(*) from public.provider_units u
         where u.provider_id = p.id and u.status = 'active'
      ),
      'services', (
        select coalesce(jsonb_agg(ps.service_type_id order by ps.service_type_id), '[]'::jsonb)
          from public.provider_specializations ps where ps.provider_id = p.id
      )
    )
    from public.providers p
    where p.org_code = v_code
  );
end;
$function$;

create or replace function public.create_join_request(p_org_code text)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_profile public.profiles;
  v_org     public.providers;
  v_id      uuid;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null or v_profile.role <> 'driver'::public.user_role then
    raise exception 'NOT_DRIVER';
  end if;
  if v_profile.frozen_at is not null then
    raise exception 'ACCOUNT_FROZEN';
  end if;
  if not public.get_my_phone_verified() then
    raise exception 'PHONE_NOT_VERIFIED';
  end if;

  select * into v_org from public.providers
   where org_code = upper(btrim(coalesce(p_org_code, '')));
  if v_org.id is null then
    raise exception 'INVALID_ORG_CODE';
  end if;
  if coalesce(v_org.org_type, 'individual') = 'individual' then
    raise exception 'ORG_NOT_ACCEPTING';
  end if;

  if exists (
    select 1 from public.provider_units u
     where u.driver_id = auth.uid() and u.status in ('active', 'pending_join')
  ) then
    raise exception 'ALREADY_IN_ORG';
  end if;

  if exists (
    select 1 from public.provider_join_requests r
     where r.driver_id = auth.uid() and r.status = 'pending'
  ) then
    raise exception 'REQUEST_PENDING';
  end if;

  insert into public.provider_join_requests (provider_id, driver_id)
  values (v_org.id, auth.uid())
  returning id into v_id;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_org.id, null, 'join_request',
    jsonb_build_object(
      'driver_id', auth.uid(),
      'driver_name', v_profile.full_name,
      'driver_phone', v_profile.phone_number
    )
  );

  return v_id;
end;
$function$;

create or replace function public.cancel_join_request(p_request_id uuid default null)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  update public.provider_join_requests
     set status = 'cancelled', decided_at = now(), decided_by = auth.uid()
   where driver_id = auth.uid()
     and status = 'pending'
     and (p_request_id is null or id = p_request_id);

  if not found then
    raise exception 'REQUEST_NOT_FOUND';
  end if;
end;
$function$;

create or replace function public.list_org_join_requests()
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
      'id', r.id,
      'driver_id', r.driver_id,
      'driver_name', pf.full_name,
      'driver_phone', pf.phone_number,
      'created_at', r.created_at
    ) order by r.created_at)
    from public.provider_join_requests r
    join public.profiles pf on pf.id = r.driver_id
    where r.provider_id = auth.uid() and r.status = 'pending'
  ), '[]'::jsonb);
end;
$function$;

create or replace function public.decide_org_join_request(
  p_request_id uuid,
  p_approve    boolean,
  p_unit_id    uuid default null
)
returns uuid
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_req    public.provider_join_requests;
  v_org    public.providers;
  v_driver public.profiles;
  v_unit   public.provider_units;
  v_label  text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then raise exception 'NOT_PROVIDER'; end if;

  select * into v_req from public.provider_join_requests
   where id = p_request_id and provider_id = auth.uid() and status = 'pending';
  if v_req.id is null then raise exception 'REQUEST_NOT_FOUND'; end if;

  if not p_approve then
    update public.provider_join_requests
       set status = 'rejected', decided_at = now(), decided_by = auth.uid()
     where id = v_req.id;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_req.driver_id, null, 'join_rejected',
      jsonb_build_object('provider_id', v_org.id, 'workshop_name', v_org.workshop_name)
    );
    return null;
  end if;

  if coalesce(v_org.org_type, 'individual') = 'individual' then
    raise exception 'ORG_NOT_ACCEPTING';
  end if;

  select * into v_driver from public.profiles where id = v_req.driver_id;
  if v_driver.id is null or v_driver.role <> 'driver'::public.user_role or v_driver.frozen_at is not null then
    raise exception 'INVALID_DRIVER';
  end if;
  if exists (
    select 1 from public.provider_units u
     where u.driver_id = v_driver.id and u.status in ('active', 'pending_join')
  ) then
    raise exception 'DRIVER_BUSY';
  end if;

  if p_unit_id is not null then
    select * into v_unit from public.provider_units
     where id = p_unit_id and provider_id = auth.uid();
    if v_unit.id is null then raise exception 'UNIT_NOT_FOUND'; end if;
    if v_unit.driver_id is not null then raise exception 'UNIT_OCCUPIED'; end if;

    update public.provider_units
       set driver_id = v_driver.id, status = 'active', updated_at = now()
     where id = v_unit.id;
  else
    insert into public.provider_units (
      provider_id, driver_id, status, label,
      is_online, latitude, longitude, location_accuracy, location_updated_at
    ) values (
      auth.uid(), v_driver.id, 'active', coalesce(nullif(btrim(v_driver.full_name), ''), 'وحدة جديدة'),
      false, v_org.latitude, v_org.longitude, v_org.location_accuracy, v_org.location_updated_at
    )
    returning * into v_unit;

    insert into public.provider_unit_specializations (unit_id, service_type_id)
    select v_unit.id, ps.service_type_id
      from public.provider_specializations ps
     where ps.provider_id = auth.uid()
    on conflict do nothing;
  end if;

  update public.provider_join_requests
     set status = 'approved', decided_at = now(), decided_by = auth.uid(), unit_id = v_unit.id
   where id = v_req.id;

  v_label := coalesce(nullif(btrim(v_unit.label), ''), 'وحدة');

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_driver.id, null, 'join_approved',
    jsonb_build_object(
      'provider_id', v_org.id,
      'workshop_name', v_org.workshop_name,
      'unit_label', v_label
    )
  );

  return v_unit.id;
end;
$function$;

create or replace function public.get_my_driver_home()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_profile public.profiles;
  v_unit    public.provider_units;
  v_org     public.providers;
  v_req     public.provider_join_requests;
  v_req_org public.providers;
  v_org_phone text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_profile from public.profiles where id = auth.uid();
  if v_profile.id is null or v_profile.role <> 'driver'::public.user_role then
    raise exception 'NOT_DRIVER';
  end if;

  select * into v_unit from public.provider_units
   where driver_id = auth.uid() and status in ('active', 'paused', 'pending_join')
   order by created_at
   limit 1;

  if v_unit.id is not null then
    select * into v_org from public.providers where id = v_unit.provider_id;
    select phone_number into v_org_phone from public.profiles where id = v_org.id;
  end if;

  select * into v_req from public.provider_join_requests
   where driver_id = auth.uid() and status = 'pending'
   order by created_at desc
   limit 1;

  if v_req.id is not null then
    select * into v_req_org from public.providers where id = v_req.provider_id;
  end if;

  return jsonb_build_object(
    'profile', jsonb_build_object(
      'full_name', v_profile.full_name,
      'phone_number', v_profile.phone_number,
      'frozen', v_profile.frozen_at is not null
    ),
    'unit', case when v_unit.id is null then null else jsonb_build_object(
      'id', v_unit.id,
      'label', v_unit.label,
      'status', v_unit.status,
      'is_online', v_unit.is_online,
      'make', v_unit.make,
      'model', v_unit.model,
      'year', v_unit.year,
      'plate_number', v_unit.plate_number,
      'color', v_unit.color
    ) end,
    'org', case when v_unit.id is null then null else jsonb_build_object(
      'id', v_org.id,
      'workshop_name', v_org.workshop_name,
      'org_type', coalesce(v_org.org_type, 'individual'),
      'address', v_org.address,
      'phone_number', v_org_phone,
      'dispatch_mode', coalesce(v_org.dispatch_mode, 'broadcast'),
      'pricing_mode', coalesce(v_org.pricing_mode, 'driver')
    ) end,
    'request', case when v_req.id is null then null else jsonb_build_object(
      'id', v_req.id,
      'provider_id', v_req.provider_id,
      'workshop_name', v_req_org.workshop_name,
      'org_type', coalesce(v_req_org.org_type, 'individual'),
      'created_at', v_req.created_at
    ) end
  );
end;
$function$;

create or replace function public.leave_org()
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit public.provider_units;
  v_name text;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_unit from public.provider_units
   where driver_id = auth.uid() and status in ('active', 'paused')
   order by created_at
   limit 1;
  if v_unit.id is null then raise exception 'NOT_IN_ORG'; end if;

  if exists (
    select 1 from public.orders o where o.unit_id = v_unit.id and o.status = 'confirmed'
  ) then
    raise exception 'UNIT_BUSY';
  end if;

  select full_name into v_name from public.profiles where id = auth.uid();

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
    v_unit.provider_id, null, 'driver_left',
    jsonb_build_object('driver_id', auth.uid(), 'driver_name', v_name)
  );
end;
$function$;

create or replace function public.driver_unit_heartbeat(
  p_latitude  double precision default null,
  p_longitude double precision default null,
  p_accuracy  double precision default null,
  p_online    boolean default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit  public.provider_units;
  v_other record;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if p_latitude is not null and (p_latitude < -90 or p_latitude > 90) then
    raise exception 'INVALID_LATITUDE';
  end if;
  if p_longitude is not null and (p_longitude < -180 or p_longitude > 180) then
    raise exception 'INVALID_LONGITUDE';
  end if;

  select * into v_unit from public.provider_units
   where driver_id = auth.uid() and status = 'active'
   order by created_at
   limit 1;
  if v_unit.id is null then raise exception 'NOT_IN_ORG'; end if;

  update public.provider_units
     set is_online = coalesce(p_online, is_online),
         latitude = coalesce(p_latitude, latitude),
         longitude = coalesce(p_longitude, longitude),
         location_accuracy = coalesce(p_accuracy, location_accuracy),
         location_updated_at = case
           when p_latitude is not null or p_longitude is not null or p_online is true then now()
           else location_updated_at
         end,
         logged_out_at = case
           when p_online is false then now()
           when p_online is true then null
           else logged_out_at
         end,
         updated_at = now()
   where id = v_unit.id;

  if coalesce(p_online, v_unit.is_online) then
    update public.providers
       set is_online = true,
           latitude = coalesce(p_latitude, v_unit.latitude, latitude),
           longitude = coalesce(p_longitude, v_unit.longitude, longitude),
           location_accuracy = coalesce(p_accuracy, v_unit.location_accuracy, location_accuracy),
           location_updated_at = now(),
           logged_out_at = null
     where id = v_unit.provider_id;
  else
    select u.latitude, u.longitude, u.location_accuracy into v_other
      from public.provider_units u
     where u.provider_id = v_unit.provider_id
       and u.id <> v_unit.id
       and u.status = 'active'
       and u.is_online
     order by u.location_updated_at desc nulls last
     limit 1;

    update public.providers
       set is_online = v_other.latitude is not null,
           latitude = coalesce(v_other.latitude, latitude),
           longitude = coalesce(v_other.longitude, longitude),
           location_accuracy = coalesce(v_other.location_accuracy, location_accuracy),
           location_updated_at = case when v_other.latitude is not null then now() else location_updated_at end,
           logged_out_at = now()
     where id = v_unit.provider_id;
  end if;
end;
$function$;
