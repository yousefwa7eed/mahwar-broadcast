-- 20261123222733 — تحويل نوع الحساب: مزوّد فردي ⇄ مؤسسة
-- مُطبَّق على المشروع الحي كـ 20261123222733.
--
-- * الترقية إلى مؤسسة تتطلب رقم سجل تجاري (مثل التسجيل)، وتُبقي وحدة
--   المالك الحالية كما هي.
-- * العودة إلى فردي لا تتم إلا بوحدة واحدة يملكها صاحب الحساب: تُرفض
--   المؤسسة التي لها وحدات متعددة أو وحدات مسندة لسواق، والوحدة الفارغة
--   تُنسب للمالك، وإن لم توجد وحدة تُنشأ من بيانات عربية المالك (نفس منطق
--   المؤسسة الفردية في trigger التخصصات).
-- * طلبات الانضمام المعلّقة تُرفض تلقائيًا عند العودة إلى فردي مع إشعار
--   السواق (join_rejected) — المؤسسة الفردية لا تقبل انضمامًا.
-- * العودة إلى فردي تعيد dispatch_mode='broadcast' و pricing_mode='driver'
--   لأنهما إعدادات مؤسسة لا معنى لها في الحساب الفردي.
-- SECURITY DEFINER: provider_units / provider_join_requests تحت FORCE RLS.

create or replace function public.update_org_type(
  p_org_type          text,
  p_commercial_reg_no text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_org      public.providers;
  v_type     text;
  v_reg      text;
  v_units    integer;
  v_unit     public.provider_units;
  v_new_unit uuid;
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;

  select * into v_org from public.providers where id = auth.uid();
  if v_org.id is null then raise exception 'NOT_PROVIDER'; end if;

  v_type := lower(btrim(coalesce(p_org_type, '')));
  if v_type not in ('individual', 'company') then
    raise exception 'INVALID_ORG_TYPE';
  end if;

  if v_type = coalesce(v_org.org_type, 'individual') then
    return public.get_my_org();
  end if;

  if v_type = 'company' then
    v_reg := nullif(btrim(coalesce(p_commercial_reg_no, '')), '');
    if v_reg is null then
      v_reg := nullif(btrim(coalesce(v_org.commercial_reg_no, '')), '');
    end if;
    if v_reg is null then
      raise exception 'MISSING_COMMERCIAL_REG';
    end if;

    update public.providers
       set org_type = 'company',
           commercial_reg_no = v_reg
     where id = v_org.id;
  else
    select count(*) into v_units
      from public.provider_units u
     where u.provider_id = v_org.id;

    if v_units > 1 then
      raise exception 'ORG_HAS_UNITS';
    end if;

    if v_units = 1 then
      select * into v_unit
        from public.provider_units u
       where u.provider_id = v_org.id;
      if v_unit.driver_id is not null and v_unit.driver_id <> v_org.id then
        raise exception 'ORG_HAS_UNITS';
      end if;
    end if;

    insert into public.notifications (user_id, order_id, type, metadata)
    select r.driver_id, null, 'join_rejected',
           jsonb_build_object('provider_id', v_org.id, 'workshop_name', v_org.workshop_name)
      from public.provider_join_requests r
     where r.provider_id = v_org.id and r.status = 'pending';

    update public.provider_join_requests
       set status = 'rejected', decided_at = now(), decided_by = auth.uid()
     where provider_id = v_org.id and status = 'pending';

    update public.providers
       set org_type = 'individual',
           commercial_reg_no = null,
           dispatch_mode = 'broadcast',
           pricing_mode = 'driver'
     where id = v_org.id;

    if v_units = 1 and v_unit.driver_id is null then
      update public.provider_units
         set driver_id = v_org.id,
             status = 'active',
             is_online = coalesce(v_org.is_online, false),
             latitude = v_org.latitude,
             longitude = v_org.longitude,
             location_accuracy = v_org.location_accuracy,
             location_updated_at = v_org.location_updated_at,
             updated_at = now()
       where id = v_unit.id;
    elsif v_units = 0 then
      insert into public.provider_units (
        provider_id, driver_id, status, label,
        make, model, year, plate_number, color,
        is_online, latitude, longitude, location_accuracy, location_updated_at
      )
      select v_org.id, v_org.id, 'active', 'الوحدة 1',
             c.make, c.model, c.year, c.plate_number, c.color,
             coalesce(v_org.is_online, false), v_org.latitude, v_org.longitude,
             v_org.location_accuracy, v_org.location_updated_at
        from public.providers p
        left join lateral (
          select pd.make, pd.model, pd.year, pd.plate_number, pd.color
            from public.provider_car_details pd
           where pd.provider_id = p.id
           order by pd.created_at desc
           limit 1
        ) c on true
       where p.id = v_org.id
      returning id into v_new_unit;

      insert into public.provider_unit_specializations (unit_id, service_type_id)
      select v_new_unit, ps.service_type_id
        from public.provider_specializations ps
       where ps.provider_id = v_org.id
      on conflict do nothing;
    end if;
  end if;

  return public.get_my_org();
end;
$function$;

revoke all on function public.update_org_type(text, text) from public, anon, authenticated;
grant execute on function public.update_org_type(text, text) to authenticated;
