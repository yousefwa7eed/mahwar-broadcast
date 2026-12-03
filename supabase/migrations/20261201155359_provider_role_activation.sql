-- =============================================================================
-- تفعيل تغيير الدور من لوحة الإدارة + استكمال بيانات المزوّد فورًا
--
-- المشكلة (2026-12-01): زر «تغيير الدور» في اللوحة يستدعي admin_set_role،
-- والدالة تعمل SECURITY DEFINER لكن auth.role() داخلها يبقى 'authenticated'،
-- فيرفض trigger حماية الدور (guard_role_immutable) التحديث:
--   P0001: role cannot be changed after signup (car_owner -> provider)
--
-- الحل: القفل يبقى نافذًا على أي عميل عادي، ويُرفع فقط داخل معاملة
-- admin_set_role عبر GUC محلي (mahwar.allow_role_change = 'on')، والعميل
-- لا يستطيع ضبطه (set_config غير مكشوف في PostgREST، ولا دالة عامة تضبطه).
--
-- مع تغيير الدور يبدأ المستخدم مسار إكمال بيانات المزوّد:
--   * profiles.provider_setup_required = true عند التحويل إلى provider.
--   * التطبيق يوجّهه إلى /provider-setup (بياناته الأساسية محفوظة مسبقًا).
--   * complete_provider_setup ينشئ صف providers + الوحدة + التخصصات + العربية
--     في معاملة واحدة، ثم يطفئ العلامة ليبدأ التشغيل الفعلي.
--
-- تحويل provider -> car_owner: يُرفض ما دام هناك طلب نشط، وتُوقف الوحدات
-- (paused) ويُنزل المزوّد offcharge حتى لا يظهر في الخريطة أو يستقبل طلبات
-- بصف providers قديم.
--
-- القفل الأصلي (20260918132643) يبقى مرجع السلوك: الدور ثابت بعد التسجيل
-- لأي مسار client/service aside. هذا الملف يضيف المسار الإداري الموثّق فقط.
-- =============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1) علامة إكمال إعداد المزوّد على profiles (مصدر التوجيه الوحيد للعميل)
-- ---------------------------------------------------------------------------
alter table public.profiles
  add column if not exists provider_setup_required boolean not null default false;

comment on column public.profiles.provider_setup_required is
  'true = الدور provider لكن بيانات المزوّد لم تُستكمل بعد (تحويل إداري). '
  'التطبيق يوجّه صاحبها إلى /provider-setup، وcomplete_provider_setup يطفئها.';

-- ---------------------------------------------------------------------------
-- 2) guard_role_immutable — القفل يبقى، ويُرفع للمسار الإداري الموثّق فقط
-- ---------------------------------------------------------------------------
create or replace function public.guard_role_immutable()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.role is distinct from old.role
     and coalesce(auth.role(), '') not in ('service_role', '')
     and coalesce(current_setting('mahwar.allow_role_change', true), '') <> 'on' then
    raise exception
      'ROLE_IMMUTABLE: role cannot be changed after signup (% -> %)',
      old.role,
      new.role;
  end if;
  return new;
end;
$$;

revoke execute on function public.guard_role_immutable() from public, anon, authenticated;

-- أي trigger قديم على profiles يحمل نفس رسالة القفل (انحراف محتمل بين
-- النسخة الحية والملفات) يُزال قبل تركيب الحارس الجديد، حتى لا يبقى قفل
-- مزدوج يرفض المسار الإداري. الفحص بنص الرسالة فقط، فلا يُلمس أي trigger آخر.
do $$
declare
  r record;
begin
  for r in
    select t.tgname
      from pg_trigger t
      join pg_proc p on p.oid = t.tgfoid
     where t.tgrelid = 'public.profiles'::regclass
       and not t.tgisinternal
       and (t.tgtype & 2) = 2      -- BEFORE
       and (t.tgtype & 16) = 16    -- UPDATE
       and p.proname <> 'guard_role_immutable'
       and pg_get_functiondef(p.oid) ilike '%role cannot be changed after signup%'
  loop
    execute format('drop trigger %I on public.profiles', r.tgname);
    raise notice 'dropped legacy role guard trigger %', r.tgname;
  end loop;
end $$;

drop trigger if exists profiles_role_immutable on public.profiles;
create trigger profiles_role_immutable
  before update on public.profiles
  for each row
  execute function public.guard_role_immutable();

-- مزامنة الدور إلى auth metadata (JWT التالي + موضوع FCM) — موجودة تاريخيًا،
-- نعيد تثبيتها هنا لأن تغيير الدور صار مسارًا فعليًا بعد أن كان مقفولًا.
create or replace function public.sync_auth_role_from_profile()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update auth.users
     set raw_user_meta_data = coalesce(raw_user_meta_data, '{}'::jsonb)
                              || jsonb_build_object('role', new.role)
   where id = new.id
     and coalesce(raw_user_meta_data ->> 'role', '') is distinct from new.role::text;
  return new;
end;
$$;

revoke execute on function public.sync_auth_role_from_profile() from public, anon, authenticated;

drop trigger if exists on_profile_role_updated on public.profiles;
create trigger on_profile_role_updated
  after update on public.profiles
  for each row
  when (new.role is distinct from old.role)
  execute function public.sync_auth_role_from_profile();

-- ---------------------------------------------------------------------------
-- 3) admin_set_role — تغيير الدور من اللوحة (يحل محل النسخة المعلَّقة)
-- ---------------------------------------------------------------------------
create or replace function public.admin_set_role(
  p_user_id uuid,
  p_role    text,
  p_reason  text
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_role   text := nullif(btrim(coalesce(p_role, '')), '');
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_old    text;
begin
  perform public.assert_admin();

  if p_user_id = auth.uid() then
    raise exception 'CANNOT_TARGET_SELF';
  end if;
  if v_role is null or v_role not in ('car_owner', 'provider', 'driver') then
    raise exception 'INVALID_ROLE';
  end if;
  if v_reason is null or char_length(v_reason) < 5 then
    raise exception 'REASON_REQUIRED';
  end if;

  select role::text into v_old
    from public.profiles
   where id = p_user_id
   for update;
  if not found then
    raise exception 'USER_NOT_FOUND';
  end if;
  if v_old = v_role then
    return;
  end if;

  -- الدور يقرر من الذي يستقبل الطلبات ويظهر في الخريطة؛ لا يُقلب أثناء طلب
  -- نشط حتى لا يضيع أحد الطرفين في التتبع.
  if exists (
    select 1
      from public.orders o
     where (o.car_owner_id = p_user_id or o.provider_id = p_user_id)
       and o.status not in (
         'completed'::public.order_status,
         'cancelled'::public.order_status,
         'rejected_by_provider'::public.order_status,
         'rejected_by_owner'::public.order_status
       )
  ) then
    raise exception 'ACTIVE_ORDER_EXISTS';
  end if;

  -- رفع القفل لهذه المعاملة فقط. أي استدعاء عميل آخر أثناءها لا يرى القيمة.
  perform set_config('mahwar.allow_role_change', 'on', true);

  update public.profiles
     set role = v_role::public.user_role,
         provider_setup_required = (v_role = 'provider'),
         updated_at = now()
   where id = p_user_id;

  perform set_config('mahwar.allow_role_change', 'off', true);

  -- أي بيانات مزوّد سابقة تتوقف عن العمل حتى ينهي الإعداد (أو يبقى مالكًا).
  update public.provider_units
     set is_online = false,
         status = case when status = 'active' then 'paused' else status end,
         updated_at = now()
   where provider_id = p_user_id;
  update public.providers
     set is_online = false
   where id = p_user_id;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (auth.uid(), 'set_role', p_user_id,
          jsonb_build_object('from', v_old, 'to', v_role, 'reason', v_reason));

  insert into public.notifications (user_id, type, metadata)
  values (
    p_user_id,
    'broadcast',
    jsonb_build_object(
      'title', 'تغيّر نوع حسابك',
      'body',  case
                 when v_role = 'provider'
                   then 'أصبح حسابك حساب مقدم خدمة. افتح التطبيق لإكمال بيانات ورشتك وخدماتك والبدء في استقبال الطلبات — بياناتك الأساسية محفوظة.'
                 when v_role = 'car_owner'
                   then 'أصبح حسابك حساب صاحب سيارة. يمكنك طلب الخدمات الآن.'
                 else 'تغيّر نوع حسابك من الإدارة. أعد فتح التطبيق لمتابعة استخدام الحساب.'
               end
    )
  );
end;
$function$;

revoke all on function public.admin_set_role(uuid, text, text) from public, anon, authenticated;
grant execute on function public.admin_set_role(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4) complete_provider_setup — يحوّل «حسابًا محوَّلًا» إلى مزوّد عامل
--    كل ما يحتاجه التشغيل في معاملة واحدة:
--      providers + provider_car_details + provider_specializations + الوحدة
--    ثم يطفئ profiles.provider_setup_required.
--    نفس قيود التسجيل (handle_new_user) حتى لا يوجد مسار أضعف من الآخر.
-- ---------------------------------------------------------------------------
create or replace function public.complete_provider_setup(
  p_org_type          text,
  p_workshop_name     text,
  p_address           text,
  p_lat               double precision,
  p_lng               double precision,
  p_support_scope     text,
  p_work_mode         text,
  p_specializations   text[],
  p_vehicle_make      text    default null,
  p_vehicle_model     text    default null,
  p_vehicle_year      integer default null,
  p_vehicle_plate     text    default null,
  p_vehicle_color     text    default null,
  p_commercial_reg_no text    default null,
  p_national_id       text    default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_uid           uuid := auth.uid();
  v_role          text;
  v_cur_nid       text;
  v_nid_new       text;
  v_org_type      text;
  v_workshop      text;
  v_address       text;
  v_scope         public.support_scope;
  v_work_mode     text;
  v_commercial    text;
  v_make          text;
  v_model         text;
  v_plate         text;
  v_color         text;
  v_specs         text[];
  v_unit_id       uuid;
  v_has_vehicle   boolean;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select role::text, national_id
    into v_role, v_cur_nid
    from public.profiles
   where id = v_uid
   for update;
  if not found then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if v_role <> 'provider' then
    raise exception 'NOT_PROVIDER';
  end if;

  v_org_type := lower(coalesce(nullif(btrim(coalesce(p_org_type, '')), ''), 'individual'));
  if v_org_type not in ('individual', 'company') then
    raise exception 'INVALID_ORG_TYPE';
  end if;

  v_workshop := nullif(btrim(coalesce(p_workshop_name, '')), '');
  if v_workshop is null then
    raise exception 'MISSING_WORKSHOP_NAME';
  end if;

  v_address := nullif(btrim(coalesce(p_address, '')), '');
  if v_address is null then
    raise exception 'MISSING_ADDRESS';
  end if;

  if p_lat is null then
    raise exception 'MISSING_LATITUDE';
  end if;
  if p_lng is null then
    raise exception 'MISSING_LONGITUDE';
  end if;
  if p_lat < -90 or p_lat > 90 then
    raise exception 'INVALID_LATITUDE';
  end if;
  if p_lng < -180 or p_lng > 180 then
    raise exception 'INVALID_LONGITUDE';
  end if;

  v_scope := case lower(coalesce(p_support_scope, 'both'))
               when 'both' then 'both'::public.support_scope
               when 'emergency' then 'emergency'::public.support_scope
               when 'roadside' then 'emergency'::public.support_scope
               when 'on_site' then 'on_site'::public.support_scope
               when 'onsite' then 'on_site'::public.support_scope
               else null
             end;
  if v_scope is null then
    raise exception 'INVALID_SUPPORT_SCOPE';
  end if;

  if v_org_type = 'company' then
    v_work_mode := null;
    v_commercial := nullif(btrim(coalesce(p_commercial_reg_no, '')), '');
    if v_commercial is null then
      raise exception 'MISSING_COMMERCIAL_REG';
    end if;
  else
    v_work_mode := lower(nullif(btrim(coalesce(p_work_mode, '')), ''));
    v_commercial := null;
    if v_work_mode is null or v_work_mode not in ('own_vehicle', 'rental', 'workshop_only') then
      raise exception 'INVALID_WORK_MODE';
    end if;
    -- ورشة/معدات بدون عربية خدمة = خدمة موقعية فقط، مهما اختار.
    if v_work_mode = 'workshop_only' then
      v_scope := 'on_site'::public.support_scope;
    end if;
  end if;

  v_make  := nullif(btrim(coalesce(p_vehicle_make, '')), '');
  v_model := nullif(btrim(coalesce(p_vehicle_model, '')), '');
  v_plate := nullif(btrim(coalesce(p_vehicle_plate, '')), '');
  v_color := nullif(btrim(coalesce(p_vehicle_color, '')), '');

  if v_work_mode = 'own_vehicle' and (v_make is null or v_model is null) then
    raise exception 'WORK_MODE_REQUIRES_VEHICLE';
  end if;

  v_specs := coalesce(
    array(
      select distinct btrim(x)
        from unnest(coalesce(p_specializations, '{}'::text[])) as t(x)
       where btrim(x) <> ''
    ),
    '{}'::text[]
  );
  if coalesce(array_length(v_specs, 1), 0) = 0 then
    raise exception 'MISSING_SPECIALIZATION';
  end if;
  if exists (
    select 1
      from unnest(v_specs) as s(x)
     where not exists (select 1 from public.service_types st where st.id = s.x)
  ) then
    raise exception 'INVALID_SPECIALIZATION';
  end if;

  -- الرقم القومي كان إلزاميًا في تسجيل المزوّد؛ لا نسمح بمسارات أضعف.
  v_nid_new := nullif(
    translate(btrim(coalesce(p_national_id, '')),
              '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789'),
    ''
  );
  if v_cur_nid is null and v_nid_new is null then
    raise exception 'MISSING_NATIONAL_ID';
  end if;
  if v_nid_new is not null and v_nid_new is distinct from v_cur_nid then
    if exists (
      select 1
        from public.profiles p
       where p.id <> v_uid
         and translate(p.national_id, '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹', '01234567890123456789') = v_nid_new
    ) then
      raise exception 'NATIONAL_ID_EXISTS';
    end if;
  end if;

  update public.profiles
     set national_id = coalesce(v_nid_new, national_id),
         provider_setup_required = false,
         updated_at = now()
   where id = v_uid;

  v_has_vehicle := (v_org_type = 'individual' and v_work_mode = 'own_vehicle');

  insert into public.providers (
    id, workshop_name, address, latitude, longitude, support_scope,
    has_vehicle, vehicle_specs, org_type, commercial_reg_no, work_mode,
    workplace_lat, workplace_lng, workplace_address, workplace_set_at,
    is_online, created_at
  ) values (
    v_uid, v_workshop, v_address, p_lat, p_lng, v_scope,
    v_has_vehicle, null, v_org_type, v_commercial, v_work_mode,
    case when v_scope <> 'emergency' then p_lat end,
    case when v_scope <> 'emergency' then p_lng end,
    case when v_scope <> 'emergency' then v_address end,
    case when v_scope <> 'emergency' then now() end,
    false, now()
  )
  on conflict (id) do update
     set workshop_name = excluded.workshop_name,
         address = excluded.address,
         latitude = excluded.latitude,
         longitude = excluded.longitude,
         support_scope = excluded.support_scope,
         has_vehicle = excluded.has_vehicle,
         vehicle_specs = null,
         org_type = excluded.org_type,
         commercial_reg_no = excluded.commercial_reg_no,
         work_mode = excluded.work_mode,
         workplace_lat = excluded.workplace_lat,
         workplace_lng = excluded.workplace_lng,
         workplace_address = excluded.workplace_address,
         workplace_set_at = excluded.workplace_set_at,
         is_online = false;

  -- عربية الخدمة: صف واحد فقط، ونفس منطق set_my_work_mode.
  delete from public.provider_car_details where provider_id = v_uid;
  if v_has_vehicle then
    insert into public.provider_car_details (
      provider_id, make, model, year, plate_number, color, created_at
    ) values (
      v_uid, v_make, v_model, p_vehicle_year, v_plate, v_color, now()
    );
  end if;

  delete from public.provider_specializations ps
   where ps.provider_id = v_uid
     and not (ps.service_type_id = any (v_specs));
  insert into public.provider_specializations (provider_id, service_type_id)
  select v_uid, s from unnest(v_specs) as s
  on conflict do nothing;

  -- الفردي: وحدة واحدة تحمل صاحبه. (trigger التخصصات ينشئها إن لم تكن موجودة)
  if v_org_type = 'individual' then
    select id into v_unit_id
      from public.provider_units
     where provider_id = v_uid
     order by created_at
     limit 1;

    if v_unit_id is null then
      insert into public.provider_units (
        provider_id, driver_id, status, label,
        is_online, latitude, longitude, location_accuracy, location_updated_at
      ) values (
        v_uid, v_uid, 'active', 'الوحدة 1',
        false, p_lat, p_lng, null, now()
      )
      returning id into v_unit_id;
    end if;

    update public.provider_units
       set driver_id = v_uid,
           status = 'active',
           label = coalesce(nullif(btrim(label), ''), 'الوحدة 1'),
           make = case when v_has_vehicle then v_make else null end,
           model = case when v_has_vehicle then v_model else null end,
           year = case when v_has_vehicle then p_vehicle_year else null end,
           plate_number = case when v_has_vehicle then v_plate else null end,
           color = case when v_has_vehicle then v_color else null end,
           is_online = false,
           latitude = p_lat,
           longitude = p_lng,
           location_updated_at = now(),
           updated_at = now()
     where id = v_unit_id;

    delete from public.provider_unit_specializations us
     where us.unit_id = v_unit_id
       and not (us.service_type_id = any (v_specs));
    insert into public.provider_unit_specializations (unit_id, service_type_id)
    select v_unit_id, s from unnest(v_specs) as s
    on conflict do nothing;
  end if;

  return public.get_my_org();
end;
$function$;

revoke all on function public.complete_provider_setup(
  text, text, text, double precision, double precision, text, text,
  text[], text, text, integer, text, text, text, text
) from public, anon;
grant execute on function public.complete_provider_setup(
  text, text, text, double precision, double precision, text, text,
  text[], text, text, integer, text, text, text, text
) to authenticated;

commit;

-- =============================================================================
-- تحقّق بعد التطبيق (شغّل هذا وحده):
-- 1) النسخة الجديدة للحارس والدوال الثلاث موجودة:
--   select p.proname, pg_get_function_identity_arguments(p.oid) as args
--     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public'
--      and p.proname in ('guard_role_immutable', 'admin_set_role',
--                        'complete_provider_setup', 'sync_auth_role_from_profile')
--    order by p.proname;
--    (النتيجة المتوقعة 4 صفوف)
--
-- 2) العمود أُضيف:
--   select column_name, data_type, column_default
--     from information_schema.columns
--    where table_schema = 'public' and table_name = 'profiles'
--      and column_name = 'provider_setup_required';
--
-- 3) لا يوجد حارس دور قديم متبقٍ على profiles:
--   select t.tgname, p.proname
--     from pg_trigger t join pg_proc p on p.oid = t.tgfoid
--    where t.tgrelid = 'public.profiles'::regclass and not t.tgisinternal
--    order by t.tgname;
--    (يجب أن يظهر profiles_role_immutable مرتبطًا بـ guard_role_immutable،
--     وon_profile_role_updated، وأي trigger آخر معروف مثل updated_at)
--
-- 4) اختبار فعلي: من اللوحة اضغط «تغيير الدور» لحساب owner → provider،
--    ثم تحقق:
--   select role, provider_setup_required from public.profiles
--    where phone_number = '<رقم الحساب>';
--    (المتوقع: provider | t)
-- =============================================================================
