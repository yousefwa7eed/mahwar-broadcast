-- 20261120235532 — تحويل providers إلى «حساب مؤسسة» (فردية أو شركة)
-- مُطبَّق على المشروع الحي كـ 20261120235532.
--
-- المرحلة 1/أ — تحويل providers إلى «حساب مؤسسة» (فردية أو شركة)
--
-- المزوّد الحالي = مؤسسة فردية بوحدة واحدة. الجدول نفسه يبقى هوية الحساب،
-- فلا تتغير مراجع orders.provider_id ولا التقييمات ولا أي RLS قائم.
--
--   org_type          : individual | company
--   org_code          : كود انضمام قصير (يُنشأ تلقائياً) — QR المؤسسة لاحقاً
--   dispatch_mode     : manual | broadcast  (إعداد المؤسسة)
--   pricing_mode      : driver | org        (إعداد المؤسسة)
--   commercial_reg_no : السجل التجاري (اختياري)
--
-- لا تغيير على أي بيانات عميل أو طلب. الأعمدة كلها add-if-not-exists.

alter table public.providers
  add column if not exists org_type          text not null default 'individual',
  add column if not exists org_code          text,
  add column if not exists dispatch_mode     text not null default 'broadcast',
  add column if not exists pricing_mode      text not null default 'driver',
  add column if not exists commercial_reg_no text;

alter table public.providers drop constraint if exists providers_org_type_check;
alter table public.providers add constraint providers_org_type_check
  check (org_type in ('individual', 'company'));

alter table public.providers drop constraint if exists providers_dispatch_mode_check;
alter table public.providers add constraint providers_dispatch_mode_check
  check (dispatch_mode in ('manual', 'broadcast'));

alter table public.providers drop constraint if exists providers_pricing_mode_check;
alter table public.providers add constraint providers_pricing_mode_check
  check (pricing_mode in ('driver', 'org'));

create unique index if not exists providers_org_code_key
  on public.providers (org_code)
  where org_code is not null;

comment on column public.providers.org_type is
  'individual = مزوّد فردي (ورشة/ونش فرد) بوحدة واحدة، company = مؤسسة بعدة وحدات.';
comment on column public.providers.org_code is
  'كود انضمام قصير تشاركه المؤسسة مع سواقيها. يُنشأ تلقائياً عند التسجيل.';
comment on column public.providers.dispatch_mode is
  'manual: الطلب يصل للمؤسسة وهي توزعه. broadcast: يصل لكل سواقي الوحدات النشطة.';
comment on column public.providers.pricing_mode is
  'driver: السواق صاحب الطلب يحدد السعر. org: التسعير باسم المؤسسة.';

-- كود انضمام فريد يُنشأ تلقائياً لو لم يُمرَّر.
-- security definer: فحص التصادم يقرأ providers وهي تحت RLS صارم.
create or replace function public.set_provider_org_code()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.org_code is null or btrim(new.org_code) = '' then
    loop
      new.org_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
      exit when not exists (
        select 1 from public.providers p where p.org_code = new.org_code
      );
    end loop;
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_providers_set_org_code on public.providers;
create trigger trg_providers_set_org_code
  before insert on public.providers
  for each row execute function public.set_provider_org_code();

-- تعمير الصف الوحيد الموجود حالياً (وأي صف قديم بلا كود).
update public.providers p
   set org_code = upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6))
 where p.org_code is null;
