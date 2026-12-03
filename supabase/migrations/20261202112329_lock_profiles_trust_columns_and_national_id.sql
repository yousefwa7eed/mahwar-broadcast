-- 20261202112329 — قيد أعمدة الثقة في public.profiles + منع مسح الرقم القومي
-- (مطبّقة على الحي بنفس الرقم الإصدار؛ المصدر: تدقيق الإطلاق SW-04/SW-05.)
--
-- المشكلة (SW-05): كل أعمدة profiles كانت قابلة للتحديث المباشر عبر PostgREST
-- بحساب المستخدم (has_column_privilege = true). الـtriggers كانت تحمي role
-- وphone_number فقط، فيقدر أي مستخدم:
--   PATCH /rest/v1/profiles?id=eq.<uid>  { "phone_verified_at": "now()" }
--   أو { "frozen_at": null }  أو { "session_revoked_at": null }
-- فيكسر التحقق بالهاتف/التجميد/سحب الجلسات بلا أي OTP، أو يُظهر نفسه على
-- خريطة الموقع العامة (public_provider_map تعتمد phone_verified_at).
--
-- الإصلاح: سحب UPDATE على مستوى الجدول وإعادة منحه على الأعمدة التي يكتبها
-- التطبيق فعلًا فقط (full_name / national_id / avatar_id / language).
-- دوال SECURITY DEFINER وservice_role يعملون كمالك الجدول فلا يتأثرون.
--
-- وأيضًا (SW-04): مزوّد/سائق لا يجوز أن يُفرّغ الرقم القومي الذي فُرض في KYC.

revoke update on table public.profiles from anon, authenticated;

grant update (full_name, national_id, avatar_id, language)
  on table public.profiles
  to authenticated;

create or replace function public.guard_provider_national_id()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  -- تحديث الذات فقط يُقيَّد؛ الأدمِن عبر دوال definer يعدّل صفوفًا أخرى،
  -- وservice_role (edge functions) يمرّ دائمًا.
  if new.national_id is null
     and old.national_id is not null
     and new.role::text in ('provider', 'driver')
     and auth.uid() = new.id
     and coalesce(auth.role(), '') <> 'service_role'
     and coalesce(current_setting('mahwar.allow_national_id_clear', true), '') <> 'on' then
    raise exception
      'NATIONAL_ID_REQUIRED: provider/driver accounts cannot clear their national id';
  end if;
  return new;
end;
$fn$;

drop trigger if exists profiles_national_id_required on public.profiles;

create trigger profiles_national_id_required
  before update of national_id on public.profiles
  for each row execute function public.guard_provider_national_id();
