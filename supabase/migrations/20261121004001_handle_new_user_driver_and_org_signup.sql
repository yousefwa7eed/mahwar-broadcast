-- 2026-11-21 — تسجيل السواق والمؤسسة: دور driver + org_type/commercial_reg_no
--
-- 1) handle_new_user يقبل الدور الجديد 'driver': تسجيل خفيف (اسم، هاتف، رقم
--    قومي، كلمة سر) بلا ورشة/عنوان/تخصصات/عربية، ولا صف له في providers.
--    انضمامه لمؤسسة يتم لاحقاً عبر طلبات الانضمام بعد موافقة المؤسسة.
-- 2) المزوّد يقبل org_type ('individual' | 'company') و commercial_reg_no.
--    الشركة: السجل التجاري إلزامي؛ العنوان والإحداثيات تبقى موقع المؤسسة،
--    والتخصصات تبقى على مستوى المؤسسة لظهورها في البحث.
-- 3) sync_unit_on_provider_specialization لا ينشئ وحدة تلقائية للشركة:
--    المؤسسة تنشئ وحداتها صراحةً وتربط السواقين بها بعد الموافقة.
-- مُطبَّق على المشروع الحي كـ 20261121004001.

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
    v_full_name      text;
    v_phone_number   text;
    v_national_id    text;
    v_role_text      text;
    v_role           public.user_role;
    v_email          text;
    v_has_vehicle    boolean;
    v_specializations text[];
    v_support_scope  public.support_scope;
    v_workshop_name  text;
    v_address        text;
    v_lat            text;
    v_lon            text;
    v_lat_num        double precision;
    v_lon_num        double precision;
    v_existing_role  text;
    v_org_type       text;
    v_commercial_reg text;
begin
    if NEW.raw_user_meta_data ->> 'signup_source' = 'admin_dashboard' then
        insert into public.unverified_account_exemptions (user_id, reason)
        values (NEW.id, 'admin dashboard control account')
        on conflict (user_id) do nothing;
        return new;
    end if;

    v_full_name    := NEW.raw_user_meta_data ->> 'full_name';
    v_phone_number := public.normalize_phone(NEW.raw_user_meta_data ->> 'phone_number');
    v_national_id  := NEW.raw_user_meta_data ->> 'national_id';
    v_role_text    := NEW.raw_user_meta_data ->> 'role';
    v_workshop_name := NEW.raw_user_meta_data ->> 'workshop_name';
    v_address       := NEW.raw_user_meta_data ->> 'address';
    v_lat           := NEW.raw_user_meta_data ->> 'latitude';
    v_lon           := NEW.raw_user_meta_data ->> 'longitude';

    if v_role_text is null or btrim(v_role_text) = '' then
        raise exception 'MISSING_ROLE: a role (car_owner, provider or driver) is required at signup';
    end if;

    if v_role_text not in ('car_owner', 'provider', 'driver') then
        raise exception 'INVALID_ROLE: role % is not a valid signup role (expected car_owner, provider or driver)', v_role_text;
    end if;

    v_role := v_role_text::public.user_role;

    if NEW.email is null or NEW.email = '' then
        v_email := coalesce(v_phone_number, '') || '@mahwar.app';
    else
        v_email := NEW.email;
    end if;

    if v_role = 'provider'::public.user_role then
        v_org_type := lower(coalesce(nullif(btrim(NEW.raw_user_meta_data ->> 'org_type'), ''), 'individual'));
        if v_org_type not in ('individual', 'company') then
            raise exception 'INVALID_ORG_TYPE: org_type must be individual or company';
        end if;

        v_commercial_reg := nullif(btrim(coalesce(NEW.raw_user_meta_data ->> 'commercial_reg_no', '')), '');
        if v_org_type = 'company' and v_commercial_reg is null then
            raise exception 'MISSING_COMMERCIAL_REG: commercial registration number is required for company accounts';
        end if;
        if v_org_type <> 'company' then
            v_commercial_reg := null;
        end if;

        if v_national_id is null or btrim(v_national_id) = '' then
            raise exception 'MISSING_NATIONAL_ID: national ID is required for provider accounts';
        end if;

        if v_workshop_name is null or btrim(v_workshop_name) = '' then
            raise exception 'MISSING_WORKSHOP_NAME: workshop name is required for provider accounts';
        end if;

        if v_address is null or btrim(v_address) = '' then
            raise exception 'MISSING_ADDRESS: workshop address is required for provider accounts';
        end if;

        if v_lat is null or btrim(v_lat) = '' then
            raise exception 'MISSING_LATITUDE: latitude location is required for provider accounts';
        end if;

        if v_lon is null or btrim(v_lon) = '' then
            raise exception 'MISSING_LONGITUDE: longitude location is required for provider accounts';
        end if;

        begin
            v_lat_num := v_lat::double precision;
            v_lon_num := v_lon::double precision;
        exception when others then
            raise exception 'INVALID_LOCATION: latitude/longitude must be numeric';
        end;

        if v_lat_num < -90 or v_lat_num > 90 then
            raise exception 'INVALID_LATITUDE: latitude must be between -90 and 90';
        end if;

        if v_lon_num < -180 or v_lon_num > 180 then
            raise exception 'INVALID_LONGITUDE: longitude must be between -180 and 180';
        end if;

        v_specializations := array(
            select btrim(x)
            from jsonb_array_elements_text(
                coalesce(NEW.raw_user_meta_data -> 'specializations', '[]'::jsonb)
            ) as t(x)
            where btrim(x) <> ''
        );

        if array_length(v_specializations, 1) is null then
            raise exception 'MISSING_SPECIALIZATION: at least one specialization is required for provider accounts';
        end if;
    end if;

    if v_role = 'driver'::public.user_role then
        if v_national_id is null or btrim(v_national_id) = '' then
            raise exception 'MISSING_NATIONAL_ID: national ID is required for driver accounts';
        end if;
    end if;

    if v_phone_number is not null and v_phone_number != '' then
        select p.role::text into v_existing_role
        from public.profiles p
        where p.phone_number = v_phone_number
           or public.normalize_phone(p.phone_number) = v_phone_number
        limit 1;

        if v_existing_role is not null then
            raise exception 'ACCOUNT_EXISTS_AS:%', v_existing_role;
        end if;
    end if;

    if v_national_id is not null and v_national_id <> '' then
        if exists (
            select 1 from public.profiles
            where translate(national_id, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹'::text, '01234567890123456789'::text) =
                  translate(v_national_id, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹'::text, '01234567890123456789'::text)
        ) then
            raise exception 'NATIONAL_ID_EXISTS: national ID is already registered';
        end if;
    end if;

    v_support_scope := case
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'emergency' then 'emergency'::public.support_scope
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'roadside' then 'emergency'::public.support_scope
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'on_site' then 'on_site'::public.support_scope
        when lower(coalesce(NEW.raw_user_meta_data ->> 'support_scope', 'both')) = 'onsite' then 'on_site'::public.support_scope
        else 'both'::public.support_scope
    end;

    insert into public.profiles (
        id, email, full_name, phone_number, national_id, role, created_at, updated_at
    ) values (
        NEW.id,
        v_email,
        coalesce(v_full_name, split_part(v_email, '@', 1), 'مستخدم'),
        v_phone_number,
        case when v_national_id = '' then null else v_national_id end,
        v_role,
        now(),
        now()
    );

    if v_role = 'provider'::public.user_role then
        v_has_vehicle := v_org_type <> 'company'
                         and coalesce((NEW.raw_user_meta_data ->> 'has_vehicle')::boolean, false);

        insert into public.providers (
            id, workshop_name, address, latitude, longitude, support_scope,
            has_vehicle, vehicle_specs, org_type, commercial_reg_no, created_at
        ) values (
            NEW.id,
            v_workshop_name,
            v_address,
            v_lat_num,
            v_lon_num,
            v_support_scope,
            v_has_vehicle,
            case when v_org_type = 'company' then null else NEW.raw_user_meta_data ->> 'vehicle_specs' end,
            v_org_type,
            v_commercial_reg,
            now()
        );

        if v_has_vehicle then
            insert into public.provider_car_details (
                provider_id, make, model, year, plate_number, color, created_at
            ) values (
                NEW.id,
                NEW.raw_user_meta_data ->> 'vehicle_make',
                NEW.raw_user_meta_data ->> 'vehicle_model',
                nullif(NEW.raw_user_meta_data ->> 'vehicle_year', '')::integer,
                NEW.raw_user_meta_data ->> 'vehicle_plate',
                NEW.raw_user_meta_data ->> 'vehicle_color',
                now()
            );
        end if;

        insert into public.provider_specializations (provider_id, service_type_id)
        select NEW.id, s
        from unnest(v_specializations) as s;
    end if;

    if v_role = 'car_owner'::public.user_role then
        if NEW.raw_user_meta_data ->> 'vehicle_trim_id' is null
           or btrim(NEW.raw_user_meta_data ->> 'vehicle_trim_id') = '' then
            raise exception 'MISSING_VEHICLE: a vehicle is required for car_owner accounts';
        end if;

        if NEW.raw_user_meta_data ->> 'vehicle_model_year' is null
           or btrim(NEW.raw_user_meta_data ->> 'vehicle_model_year') = '' then
            raise exception 'MISSING_VEHICLE_YEAR: vehicle model year is required';
        end if;

        if NEW.raw_user_meta_data ->> 'vehicle_color_id' is null
           or btrim(NEW.raw_user_meta_data ->> 'vehicle_color_id') = '' then
            raise exception 'MISSING_VEHICLE_COLOR: vehicle color is required';
        end if;

        insert into public.vehicles (
            user_id, trim_id, model_year, color_id,
            plate_letters, plate_digits, is_default, created_at
        ) values (
            NEW.id,
            NEW.raw_user_meta_data ->> 'vehicle_trim_id',
            nullif(NEW.raw_user_meta_data ->> 'vehicle_model_year', '')::integer,
            NEW.raw_user_meta_data ->> 'vehicle_color_id',
            nullif(btrim(NEW.raw_user_meta_data ->> 'vehicle_plate_letters'), ''),
            nullif(btrim(NEW.raw_user_meta_data ->> 'vehicle_plate_digits'), ''),
            true,
            now()
        );
    end if;

    return new;
end;
$function$;

-- الشركة لا تحصل على وحدة تلقائية من التخصصات؛ وحداتها تُنشأ صراحةً.
create or replace function public.sync_unit_on_provider_specialization()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit uuid;
  v_org_type text;
begin
  select p.org_type into v_org_type
    from public.providers p
   where p.id = new.provider_id;

  if v_org_type = 'company' then
    return null;
  end if;

  insert into public.provider_units (
    provider_id, driver_id, status, label,
    make, model, year, plate_number, color,
    is_online, latitude, longitude, location_accuracy, location_updated_at
  )
  select p.id, p.id, 'active', 'الوحدة 1',
         c.make, c.model, c.year, c.plate_number, c.color,
         p.is_online, p.latitude, p.longitude, p.location_accuracy, p.location_updated_at
    from public.providers p
    left join lateral (
      select pd.make, pd.model, pd.year, pd.plate_number, pd.color
        from public.provider_car_details pd
       where pd.provider_id = p.id
       order by pd.created_at desc
       limit 1
    ) c on true
   where p.id = new.provider_id
     and not exists (
       select 1 from public.provider_units u where u.provider_id = p.id
     );

  select u.id into v_unit
    from public.provider_units u
   where u.provider_id = new.provider_id
     and u.status = 'active'
   order by u.created_at
   limit 1;

  if v_unit is not null then
    insert into public.provider_unit_specializations (unit_id, service_type_id)
    values (v_unit, new.service_type_id)
    on conflict do nothing;
  end if;

  return null;
end;
$function$;
