-- =============================================================================
-- order_offers — توزيع طلبات المؤسسة على الوحدات بعرض مؤقت + SMS
--
-- ⚠️ مسودة غير مُطبَّقة على المشروع الحي بعد.
--    بعد التطبيق: أعد تسمية الملف إلى
--      supabase/migrations/<version>_order_offers_schema.sql
--    حيث <version> = وقت التطبيق الفعلي، وسجّله في schema_migrations
--    و migrations_live.json.
--
-- الثوابت التي يحميها هذا الملف:
--   1) عرض واحد مفتوح لكل طلب  (فهرس فريد جزئي).
--   2) عرض واحد مفتوح لكل وحدة  (فهرس فريد جزئي) → لا تترنّ وحدة على طلبين.
--   3) الجدولان RPC-only: RLS مفعّل + FORCE، صفر سياسات، وسحب كل الصلاحيات
--      من anon/authenticated — بنفس نمط الإدارة/provider_units.
--   4) كل عرض يُحفظ صفًّا (offered/accepted/rejected/expired/cancelled)
--      ومنه يُحسب الدور العادل + تحليل كل وحدة شهريًا.
--   5) SMS العرض: صف حجز واحد لكل عرض (يمنع التكرار) + سقوف يومية قابلة
--      للتعديل في sms_cap_config. الفشل لا يوقف العرض.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 0) وضع التوزيع: broadcast → auto
--    التغيير دلالي: لم يعد «رنّ للجميع» بل «عرض متتابع بالدور».
--    نُبقي تحديث الطلبات القديمة على 'broadcast' لكن الدوال تعاملها كـ auto.
-- ---------------------------------------------------------------------------
alter table public.providers drop constraint if exists providers_dispatch_mode_check;
update public.providers
   set dispatch_mode = 'auto'
 where dispatch_mode = 'broadcast';
alter table public.providers add constraint providers_dispatch_mode_check
  check (dispatch_mode in ('manual', 'auto'));
alter table public.providers alter column dispatch_mode set default 'auto';

comment on column public.providers.dispatch_mode is
  'auto: النظام يعرض الطلب على الوحدات المتاحة بالدور (عرض متتابع، 2 دقيقة لكل عرض). '
  'manual: الطلب يصل لمدير المؤسسة وهو يسنده لوحدة، ومعها تنبيه بالتواجد على التطبيق.';

-- التطبيق القديم ما زال يرسل 'broadcast' من شاشة الإعدادات. نُطبّعه إلى 'auto'
-- قبل قيد التحقق (BEFORE trigger) حتى لا ينكسر الإعداد أثناء تدرّج النشر.
create or replace function public.normalize_dispatch_mode()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  if new.dispatch_mode = 'broadcast' then
    new.dispatch_mode := 'auto';
  end if;
  return new;
end;
$function$;

drop trigger if exists trg_normalize_dispatch_mode on public.providers;
create trigger trg_normalize_dispatch_mode
  before insert or update of dispatch_mode on public.providers
  for each row execute function public.normalize_dispatch_mode();

-- ---------------------------------------------------------------------------
-- 1) عروض الطلبات
-- ---------------------------------------------------------------------------
create table if not exists public.order_offers (
  id            uuid primary key default gen_random_uuid(),
  order_id      uuid not null references public.orders(id) on delete cascade,
  provider_id   uuid not null references public.providers(id) on delete cascade,
  unit_id       uuid not null references public.provider_units(id) on delete cascade,
  driver_id     uuid references public.profiles(id) on delete set null,
  status        text not null default 'offered'
                check (status in ('offered', 'accepted', 'rejected', 'expired', 'cancelled')),
  source        text not null default 'auto'
                check (source in ('auto', 'manual')),
  created_at    timestamptz not null default now(),
  expires_at    timestamptz not null,
  responded_at  timestamptz,
  reject_reason text
);

comment on table public.order_offers is
  'عرض طلب على وحدة مؤسسة: مصدره auto (دور) أو manual (إسناد المدير). '
  'صف واحد مفتوح لكل طلب ولكل وحدة في أي لحظة. الرفض/الانتهاء يُسجَّل ولا يمسح.';

create unique index if not exists order_offers_one_open_per_order
  on public.order_offers (order_id)
  where status = 'offered';

create unique index if not exists order_offers_one_open_per_unit
  on public.order_offers (unit_id)
  where status = 'offered';

create index if not exists order_offers_unit_month_idx
  on public.order_offers (unit_id, created_at desc);

create index if not exists order_offers_provider_open_idx
  on public.order_offers (provider_id, status, expires_at);

create index if not exists order_offers_driver_day_idx
  on public.order_offers (driver_id, created_at desc);

alter table public.order_offers enable row level security;
alter table public.order_offers force row level security;
revoke all on public.order_offers from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) سجل SMS العروض + السقوف
-- ---------------------------------------------------------------------------
create table if not exists public.order_offer_sms_log (
  id         bigint generated always as identity primary key,
  offer_id   uuid not null unique references public.order_offers(id) on delete cascade,
  result     text not null default 'sending'
             check (result in ('sending', 'sent', 'failed', 'skipped')),
  created_at timestamptz not null default now(),
  sent_at    timestamptz
);

create index if not exists order_offer_sms_log_day_idx
  on public.order_offer_sms_log (created_at desc);

alter table public.order_offer_sms_log enable row level security;
alter table public.order_offer_sms_log force row level security;
revoke all on public.order_offer_sms_log from anon, authenticated;

insert into public.sms_cap_config (key, value, note) values
  ('offer_sms_daily_cap', 200,
   'Max offer SMS across all drivers per Cairo day (result sending/sent)'),
  ('offer_sms_per_driver_daily_cap', 10,
   'Max offer SMS per driver per Cairo day (result sending/sent)')
on conflict (key) do nothing;

-- ---------------------------------------------------------------------------
-- 3) حجز إرسال SMS لعرض (يُستدعى من edge function بمفتاح service_role فقط)
--    يعيد: {status: reserved|duplicate|capped|skipped, phone, log_id}
--    الهاتف لا يُخزَّن في السجل ولا يعود لأي عميل.
-- ---------------------------------------------------------------------------
create or replace function public.reserve_order_offer_sms(p_offer_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_offer        public.order_offers;
  v_phone        text;
  v_log_id       bigint;
  v_day_start    timestamptz :=
    date_trunc('day', now() at time zone 'Africa/Cairo') at time zone 'Africa/Cairo';
  v_global_cap   integer;
  v_driver_cap   integer;
begin
  select * into v_offer
    from public.order_offers
   where id = p_offer_id
   for update;

  if v_offer.id is null
     or v_offer.status <> 'offered'
     or now() >= v_offer.expires_at then
    return jsonb_build_object('status', 'skipped');
  end if;

  if exists (select 1 from public.order_offer_sms_log where offer_id = p_offer_id) then
    return jsonb_build_object('status', 'duplicate');
  end if;

  select phone_number into v_phone
    from public.profiles
   where id = v_offer.driver_id;

  if v_phone is null or btrim(v_phone) = '' then
    insert into public.order_offer_sms_log (offer_id, result)
    values (p_offer_id, 'skipped');
    return jsonb_build_object('status', 'skipped');
  end if;

  select value into v_global_cap
    from public.sms_cap_config where key = 'offer_sms_daily_cap';
  select value into v_driver_cap
    from public.sms_cap_config where key = 'offer_sms_per_driver_daily_cap';
  v_global_cap := coalesce(v_global_cap, 200);
  v_driver_cap := coalesce(v_driver_cap, 10);

  if (
    select count(*) from public.order_offer_sms_log
     where created_at >= v_day_start
       and result in ('sending', 'sent')
  ) >= v_global_cap then
    insert into public.order_offer_sms_log (offer_id, result)
    values (p_offer_id, 'skipped');
    return jsonb_build_object('status', 'capped');
  end if;

  if (
    select count(*)
      from public.order_offer_sms_log l
      join public.order_offers o on o.id = l.offer_id
     where o.driver_id = v_offer.driver_id
       and l.created_at >= v_day_start
       and l.result in ('sending', 'sent')
  ) >= v_driver_cap then
    insert into public.order_offer_sms_log (offer_id, result)
    values (p_offer_id, 'skipped');
    return jsonb_build_object('status', 'capped');
  end if;

  insert into public.order_offer_sms_log (offer_id, result)
  values (p_offer_id, 'sending')
  returning id into v_log_id;

  return jsonb_build_object(
    'status', 'reserved',
    'phone', v_phone,
    'log_id', v_log_id
  );
end;
$function$;

revoke all on function public.reserve_order_offer_sms(uuid) from public, anon, authenticated;
grant execute on function public.reserve_order_offer_sms(uuid) to service_role;

-- ---------------------------------------------------------------------------
-- 4) إطلاق SMS العرض عبر pg_net فور إنشاء العرض
--    نفس نمط notify_push: السر من order_event_secret، والرابط من project_ref.
--    الفشل صامت ولا يمنع إنشاء العرض.
-- ---------------------------------------------------------------------------
create or replace function public.notify_order_offer_sms()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_project_ref text;
  v_secret      text;
  v_url         text;
begin
  select project_ref, secret
    into v_project_ref, v_secret
  from public.order_event_secret
  where id = 1;

  if v_secret is null or btrim(v_secret) = '' then
    return NEW;
  end if;
  if v_project_ref is null or btrim(v_project_ref) = '' then
    return NEW;
  end if;

  v_url := 'https://' || v_project_ref || '.supabase.co/functions/v1/send-offer-sms';

  perform net.http_post(
    url     := v_url,
    headers := jsonb_build_object(
      'Content-Type',         'application/json',
      'x-order-event-secret', v_secret
    ),
    body    := jsonb_build_object('offer_id', NEW.id)
  );

  return NEW;
end;
$function$;

drop trigger if exists on_order_offer_created on public.order_offers;
create trigger on_order_offer_created
  after insert on public.order_offers
  for each row
  when (new.status = 'offered')
  execute function public.notify_order_offer_sms();

-- ============================================================================
-- VERIFICATION (read-only — نفّذها بعد التطبيق)
-- ============================================================================
-- (a) الجداول:
--   select table_name from information_schema.tables
--    where table_schema='public' and table_name in ('order_offers','order_offer_sms_log');
--   -- expect: صفّان
--
-- (b) الفهارس الفريدة الجزئية:
--   select indexname from pg_indexes
--    where schemaname='public' and tablename='order_offers'
--      and indexname like 'order_offers_one_open%';
--   -- expect: order_offers_one_open_per_order, order_offers_one_open_per_unit
--
-- (c) قيد وضع التوزيع والقيم القديمة:
--   select pg_get_constraintdef(oid) from pg_constraint
--    where conname='providers_dispatch_mode_check';
--   -- expect: CHECK (dispatch_mode = ANY (ARRAY['manual'::text, 'auto'::text]))
--   select dispatch_mode, count(*) from public.providers group by 1;
--   -- expect: لا صفوف 'broadcast'
--
-- (d) السقوف:
--   select key, value from public.sms_cap_config
--    where key in ('offer_sms_daily_cap','offer_sms_per_driver_daily_cap');
--
-- (e) التريجر:
--   select tgname from pg_trigger
--    where tgrelid='public.order_offers'::regclass and not tgisinternal;
--   -- expect: on_order_offer_created
