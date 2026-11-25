-- 2026-11-21 — إصلاح create_org_unit: علم اتصال الوحدة الجديدة
--
-- الوحدة الجديدة لمؤسسة شركة تبدأ offline حتى يبثّ السواق موقعه،
-- والمؤسسة الفردية ترث حالة اتصال الحساب (نفس السلوك السابق).
-- في النسخة الأولى من الدالة كان التعبير `(p.id)::boolean` غير صالح
-- (لا يوجد cast من uuid إلى boolean)، وهو ما يظهر فقط عند الإنشاء.
-- مُطبَّق على المشروع الحي كـ 20261121004159.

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
         case when v_org_type = 'individual' then coalesce(p.is_online, false) else false end,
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
