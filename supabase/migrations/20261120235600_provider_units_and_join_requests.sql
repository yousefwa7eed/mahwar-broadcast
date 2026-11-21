-- 20261120235600 — وحدات المؤسسة (الكراسي) وطلبات انضمام السواقين
-- مُطبَّق على المشروع الحي كـ 20261120235600.
--
-- المرحلة 1/ب — وحدات المؤسسة (الكراسي) وطلبات انضمام السواقين
--
-- provider_units = العربية القابلة للإرسال: لها سواق، أونلاين، إحداثيات،
-- وتخصصات مستقلة. القفل والمسافة يصيران على مستوى الوحدة، لا الحساب.
--
-- provider_join_requests = طلب انضمام سواق لمؤسسة (يُستخدم في المرحلة 2).
-- الوحدة تُنشأ بحالة pending_join حتى الموافقة، فلا تدخل التوزيع أبداً.
--
-- الوصول المباشر ممنوع بالكامل (RLS + FORCE، صفر policies، سحب كل الصلاحيات)
-- على نمط جداول الإدارة: القراءة/الكتابة لاحقاً عبر RPCs فقط.

create table if not exists public.provider_units (
  id                 uuid primary key default gen_random_uuid(),
  provider_id        uuid not null references public.providers(id) on delete cascade,
  driver_id          uuid references public.profiles(id) on delete set null,
  status             text not null default 'vacant',
  label              text,
  make               text,
  model              text,
  year               integer,
  plate_number       text,
  color              text,
  is_online          boolean not null default false,
  latitude           double precision,
  longitude          double precision,
  location_accuracy  double precision,
  location_updated_at timestamptz,
  logged_out_at      timestamptz,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  constraint provider_units_status_check
    check (status in ('vacant', 'pending_join', 'active', 'paused')),
  constraint provider_units_lat_range
    check (latitude is null or (latitude >= -90 and latitude <= 90)),
  constraint provider_units_lng_range
    check (longitude is null or (longitude >= -180 and longitude <= 180)),
  constraint provider_units_accuracy_non_negative
    check (location_accuracy is null or location_accuracy >= 0)
);

create index if not exists provider_units_provider_idx
  on public.provider_units (provider_id);

-- سواق واحد لا يمكن أن يملك وحدتين نشطتين.
create unique index if not exists provider_units_active_driver_key
  on public.provider_units (driver_id)
  where driver_id is not null and status = 'active';

create table if not exists public.provider_unit_specializations (
  unit_id         uuid not null references public.provider_units(id) on delete cascade,
  service_type_id text not null references public.service_types(id) on delete cascade,
  primary key (unit_id, service_type_id)
);

create table if not exists public.provider_join_requests (
  id          uuid primary key default gen_random_uuid(),
  provider_id uuid not null references public.providers(id) on delete cascade,
  driver_id   uuid not null references public.profiles(id) on delete cascade,
  unit_id     uuid references public.provider_units(id) on delete set null,
  status      text not null default 'pending',
  created_at  timestamptz not null default now(),
  decided_at  timestamptz,
  decided_by  uuid references public.profiles(id) on delete set null,
  constraint provider_join_requests_status_check
    check (status in ('pending', 'approved', 'rejected', 'cancelled'))
);

create unique index if not exists provider_join_requests_pending_key
  on public.provider_join_requests (provider_id, driver_id)
  where status = 'pending';

create index if not exists provider_join_requests_provider_idx
  on public.provider_join_requests (provider_id);

alter table public.provider_units enable row level security;
alter table public.provider_units force row level security;
alter table public.provider_unit_specializations enable row level security;
alter table public.provider_unit_specializations force row level security;
alter table public.provider_join_requests enable row level security;
alter table public.provider_join_requests force row level security;

revoke all on public.provider_units from anon, authenticated;
revoke all on public.provider_unit_specializations from anon, authenticated;
revoke all on public.provider_join_requests from anon, authenticated;

comment on table public.provider_units is
  'وحدة قابلة للإرسال تحت مؤسسة: سواق + عربية + تخصصات + موقع حي. الوصول عبر RPCs فقط.';
comment on table public.provider_join_requests is
  'طلب سواق للانضمام لمؤسسة بكود الانضمام؛ الموافقة تحوّل وحدته من pending_join إلى active.';
