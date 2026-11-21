-- 20261120235619 — ربط الطلبات بالوحدات + تعمير المزوّد الحالي + مزامنة الوحدة
-- مُطبَّق على المشروع الحي كـ 20261120235619.
--
-- المرحلة 1/ج — ربط الطلبات بالوحدات + تعمير المزوّد الحالي + مزامنة الوحدة
--
-- 1) orders.unit_id: الطلب يخص وحدة محددة بعد التسعير/القبول، والقفل الفريد
--    ينتقل من (provider_id) إلى (unit_id) مع الاحتفاظ بالفهرس القديم حتى
--    تُطبَّق الدوال الجديدة (ملف h) — لا نافذة بلا حارس إطلاقاً.
-- 2) تعمير: كل مزوّد موجود → وحدة نشطة واحدة + تخصصاته + طلباته التاريخية.
-- 3) مزامنة: أي تحديث على موقع/أونلاين المزوّد الفردي ينسخ لوحدته الوحيدة،
--    فأي مسار قديم (heartbeat/لوحة) يظل يعمل دون لمسه.
-- 4) أي تسجيل جديد بعده: أول تخصص يضيفه يضمن إنشاء وحدته تلقائياً.
--
-- الإنتاج وقت التطبيق: مزوّد واحد، صفر طلبات غير منتهية → التعمير بلا أثر.

alter table public.orders
  add column if not exists unit_id       uuid references public.provider_units(id) on delete set null,
  add column if not exists dispatch_mode text,
  add column if not exists pricing_mode  text;

create index if not exists orders_unit_idx on public.orders (unit_id);

-- ---------------------------------------------------------------------------
-- 1) وحدة لكل مزوّد موجود (مع أحدث بيانات عربيته إن وُجدت)
-- ---------------------------------------------------------------------------
insert into public.provider_units (
  provider_id, driver_id, status, label,
  make, model, year, plate_number, color,
  is_online, latitude, longitude, location_accuracy, location_updated_at, logged_out_at
)
select p.id, p.id, 'active', 'الوحدة 1',
       c.make, c.model, c.year, c.plate_number, c.color,
       p.is_online, p.latitude, p.longitude, p.location_accuracy,
       p.location_updated_at, p.logged_out_at
  from public.providers p
  left join lateral (
    select pd.make, pd.model, pd.year, pd.plate_number, pd.color
      from public.provider_car_details pd
     where pd.provider_id = p.id
     order by pd.created_at desc
     limit 1
  ) c on true
 where not exists (
   select 1 from public.provider_units u where u.provider_id = p.id
 );

-- تخصصات الوحدة = تخصصات المزوّد (للمزوّدين ذوي الوحدة الواحدة فقط).
insert into public.provider_unit_specializations (unit_id, service_type_id)
select u.id, ps.service_type_id
  from public.provider_units u
  join public.provider_specializations ps on ps.provider_id = u.provider_id
 where u.status = 'active'
   and (select count(*) from public.provider_units u2 where u2.provider_id = u.provider_id) = 1
on conflict do nothing;

-- طلبات المزوّد الحالية/التاريخية تُنسب لوحدته الواحدة + لقطة إعدادات مؤسسته.
update public.orders o
   set unit_id = u.id,
       dispatch_mode = coalesce(o.dispatch_mode, p.dispatch_mode),
       pricing_mode  = coalesce(o.pricing_mode, p.pricing_mode)
  from public.provider_units u
  join public.providers p on p.id = u.provider_id
 where o.provider_id = u.provider_id
   and o.unit_id is null
   and (select count(*) from public.provider_units u2 where u2.provider_id = u.provider_id) = 1;

-- ---------------------------------------------------------------------------
-- 2) الحارس الجديد: طلب مؤكد واحد لكل وحدة
-- ---------------------------------------------------------------------------
create unique index if not exists orders_single_confirmed_per_unit
  on public.orders (unit_id)
  where status = 'confirmed' and unit_id is not null;

-- ---------------------------------------------------------------------------
-- 3) مزامنة الوحدة الوحيدة من صف المزوّد (heartbeat/أونلاين/خروج)
-- ---------------------------------------------------------------------------
create or replace function public.mirror_single_unit_from_provider()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
begin
  update public.provider_units u
     set is_online          = new.is_online,
         latitude           = new.latitude,
         longitude          = new.longitude,
         location_accuracy  = new.location_accuracy,
         location_updated_at = new.location_updated_at,
         logged_out_at      = new.logged_out_at,
         updated_at         = now()
   where u.provider_id = new.id
     and (select count(*) from public.provider_units u2 where u2.provider_id = new.id) = 1;
  return null;
end;
$function$;

drop trigger if exists trg_mirror_single_unit_from_provider on public.providers;
create trigger trg_mirror_single_unit_from_provider
  after update of is_online, latitude, longitude, location_accuracy, location_updated_at, logged_out_at
  on public.providers
  for each row execute function public.mirror_single_unit_from_provider();

-- ---------------------------------------------------------------------------
-- 4) ضمان الوحدة لأي تسجيل جديد (فردي): أول تخصص ينشئها وينسخ بيانات العربية
-- ---------------------------------------------------------------------------
create or replace function public.sync_unit_on_provider_specialization()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_unit uuid;
begin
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

drop trigger if exists trg_sync_unit_on_provider_specialization on public.provider_specializations;
create trigger trg_sync_unit_on_provider_specialization
  after insert on public.provider_specializations
  for each row execute function public.sync_unit_on_provider_specialization();
