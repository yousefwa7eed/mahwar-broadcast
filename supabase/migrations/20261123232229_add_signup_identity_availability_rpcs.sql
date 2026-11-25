-- فحص حي لتفرّد الهوية قبل التسجيل (رقم الهاتف / الرقم القومي)
--
-- لماذا: GoTrue (مع هيدر x-supabase-api-version) يستبدل أخطاء trigger
-- handle_new_user برسالة 500 {"code":"unexpected_failure","message":"Database
-- error saving new user"}، فيستحيل على التطبيق معرفة أن NATIONAL_ID_EXISTS هو
-- سبب الرفض. الفحص هنا يسبق إنشاء الحساب ويعطي التطبيق جوابًا صريحًا (وحقلًا
-- محددًا) دون كشف الدور أو صاحب الحساب.
--
-- الأمان (threat model):
-- * كلتا الدالتين SECURITY DEFINER + search_path = '' — لا اعتماد على RLS.
-- * مقيّدتان 5 محاولات/ساعة لكل قيمة (نفس نمط is_phone_available) حتى لا
--   تتحولا إلى أداة استعلام جماعي؛ الكشف الوحيد هو «القيمة مسجلة أم لا»، وهو
--   نفس ما يكشفه التسجيل نفسه (422 للهاتف / P0001 للرقم القومي).
-- * جدول المحاولات: RLS + FORCE بلا أي سياسة، وممنوع الوصول المباشر على
--   anon/authenticated.
-- * لا تُعاد أي بيانات عن صاحب القيمة — boolean فقط.

create table if not exists public.signup_check_attempts (
  id           bigint generated always as identity primary key,
  kind         text not null check (kind in ('phone', 'national_id')),
  value        text not null,
  attempted_at timestamptz not null default now(),
  found        boolean
);

alter table public.signup_check_attempts enable row level security;
alter table public.signup_check_attempts force row level security;
revoke all on public.signup_check_attempts from public, anon, authenticated;

create index if not exists signup_check_attempts_kind_value_idx
  on public.signup_check_attempts (kind, value, attempted_at desc);

-- هل الرقم القومي غير مسجّل في أي حساب؟ يُستدعى قبل إنشاء الحساب مباشرة.
create or replace function public.is_national_id_available(p_national_id text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_id      text;
  v_recent  int;
  v_limit   int := 5;
  v_attempt bigint;
  v_taken   boolean;
begin
  -- نفس طيّ الأرقام العربية/الفارسية المستخدم في is_valid_egyptian_national_id
  -- وفي الفهرس الفريد profiles_national_id_canonical_key.
  v_id := translate(
    coalesce(p_national_id, ''),
    '٠١٢٣٤٥٦٧٨٩' || '۰۱۲۳۴۵۶۷۸۹',
    '0123456789' || '0123456789'
  );

  if not public.is_valid_egyptian_national_id(v_id) then
    raise exception 'INVALID_NATIONAL_ID';
  end if;

  delete from public.signup_check_attempts
   where attempted_at < now() - interval '1 day';

  select count(*) into v_recent
  from public.signup_check_attempts
  where kind = 'national_id'
    and value = v_id
    and attempted_at > now() - interval '1 hour';

  if v_recent >= v_limit then
    raise exception 'TOO_MANY_LOOKUPS';
  end if;

  insert into public.signup_check_attempts (kind, value)
  values ('national_id', v_id)
  returning id into v_attempt;

  select exists (
    select 1
    from public.profiles p
    where translate(
      coalesce(p.national_id, ''),
      '٠١٢٣٤٥٦٧٨٩' || '۰۱۲۳۴۵۶۷۸۹',
      '0123456789' || '0123456789'
    ) = v_id
  ) into v_taken;

  update public.signup_check_attempts
     set found = v_taken
   where id = v_attempt;

  return not v_taken;
end;
$$;

-- هل رقم الهاتف غير مسجّل؟ يغطي auth.users.phone + تغيير الرقم المعلّق +
-- profiles.phone_number عبر phone_in_use — نفس تعريف is_phone_available لكن
-- قابل للنداء قبل وجود جلسة.
create or replace function public.is_signup_phone_available(p_phone text)
returns boolean
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_phone   text;
  v_recent  int;
  v_limit   int := 5;
  v_attempt bigint;
  v_taken   boolean;
begin
  v_phone := public.normalize_phone(p_phone);
  if v_phone is null or v_phone !~ '^01[0125][0-9]{8}$' then
    raise exception 'INVALID_PHONE';
  end if;

  delete from public.signup_check_attempts
   where attempted_at < now() - interval '1 day';

  select count(*) into v_recent
  from public.signup_check_attempts
  where kind = 'phone'
    and value = v_phone
    and attempted_at > now() - interval '1 hour';

  if v_recent >= v_limit then
    raise exception 'TOO_MANY_LOOKUPS';
  end if;

  insert into public.signup_check_attempts (kind, value)
  values ('phone', v_phone)
  returning id into v_attempt;

  v_taken := public.phone_in_use(v_phone, null);

  update public.signup_check_attempts
     set found = v_taken
   where id = v_attempt;

  return not v_taken;
end;
$$;

-- الدالتان مقصودتان للنداء قبل المصادقة (شاشة التسجيل)، وما عدا ذلك ممنوع.
revoke all on function public.is_national_id_available(text) from public, anon, authenticated;
revoke all on function public.is_signup_phone_available(text) from public, anon, authenticated;
grant execute on function public.is_national_id_available(text) to anon, authenticated;
grant execute on function public.is_signup_phone_available(text) to anon, authenticated;
