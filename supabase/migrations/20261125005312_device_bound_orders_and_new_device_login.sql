-- ═══════════════════════════════════════════════════════════════════════════
-- device_bound_orders_and_new_device_login
-- (applied as 20261125005312)
--
-- المشكلة: أي جهاز يسجّل نفس الحساب كان يقدر يلغي/يعدّل طلبًا أُنشئ من جهاز
-- آخر، ويبعت موقعًا بدل صاحب الطلب. الحساب الآن قد يكون على أكثر من جهاز،
-- والمطلوب: الطلب يُدار من الجهاز الذي أنشأه (والمزوّد من أول جهاز يتحرّك
-- على الطلب)، وأي جهاز آخر يُرفض.
--
-- الحل: هوية جهاز من الخادم وحده:
--   • العميل يبعت هيدر x-device-key (سرّ عشوائي ≥32 حرفًا مخزّن في التخزين
--     الآمن للجهاز) مع كل طلب HTTP — لا قيمة له في الواجهة ولا يُعرض.
--   • request_device_key() يحوّله SHA-256 وتستخدمه تطبيقات الحجز (triggers). الهيدر
--     يصل من PostgREST في request.headers (نفس آلية GoTrue)، والقراءة داخل
--     begin/exception حتى يبقى النظام آمنًا لو غاب الهيدر أو كان تالفًا.
--
-- القيود الأمنية المتعمّدة:
--   • INSERT على orders لا يرفض أبدًا — عميل قديم بلا الهيدر ينشئ طلبه عاديًا
--     (يبقى owner_device_key قد يكون NULL = طلب غير مربوط). الرفض على UPDATE
--     فقط بكود ORDER_OTHER_DEVICE.
--   • الصفوف القديمة (key = NULL) تبقى مفتوحة — لا نقفل تاريخ المستخدمين.
--   • admin/system بلا جلسة (أو uid ليس طرفًا في الطلب) يمرّ حرًا؛ إعادة
--     الإسناد من لوحة الإدارة تصفّر provider_device_key ليبدأ الجهاز الجديد.
--   • المواقع: كتابة من جهاز غير الجهاز المربوط تُسقط الصف بصمت (return null)
--     بدل رفع خطأ — تتبّع الموقع ليس عملية يقودها المستخدم ولا يصح أن يفشل
--     دفق الطلب بسببها، لكن لا يُسجَّل موقع مزيف.
--   • مراجعات السعر من المزوّد تحرس بنفس القاعدة (لا التفاف عبر جدول آخر).
--
-- التحقق (نُفّذ على المعاملات الحية قبل التطبيق وبعده، 16 تأكيدًا):
--   • مالك ينشئ بكى A → مربوط؛ تحديث من B يرفض بـ ORDER_OTHER_DEVICE؛ من A يمر.
--   • مزوّد أول إجراء من C يربط؛ من D يرفض للطلب وللـ price revision.
--   • موقع مالك/مزوّد من جهاز مختلف يُسقط؛ من الجهاز الصحيح يُخزَّن.
--   • admin يغيّر المزوّد → provider_device_key = NULL.
--   • order_device_control: 'mine' / 'other' / 'unbound' / 'none'.
--   • register_device_token من جهاز جديد لحساب له أجهزة → إشعار
--     new_device_login واحد (metadata.platform) ولا يتكرر خلال ساعة.
-- ═══════════════════════════════════════════════════════════════════════════

alter table public.orders add column if not exists owner_device_key text;
alter table public.orders add column if not exists provider_device_key text;

comment on column public.orders.owner_device_key is 'SHA-256 hex of the owner device key that created the order. NULL = legacy order (unlocked).';
comment on column public.orders.provider_device_key is 'SHA-256 hex of the provider device key bound on the provider first action. NULL = not yet bound.';

create or replace function public.request_device_key() returns text language plpgsql stable set search_path='' as $fn$
declare v_headers text; v_key text;
begin
  begin
    v_headers := nullif(current_setting('request.headers', true), '');
    if v_headers is null then return null; end if;
    v_key := nullif(btrim(v_headers::jsonb ->> 'x-device-key'), '');
  exception when others then return null;
  end;
  if v_key is null or length(v_key) < 32 or length(v_key) > 256 then return null; end if;
  return encode(extensions.digest(v_key, 'sha256'), 'hex');
end; $fn$;

comment on function public.request_device_key() is 'SHA-256 hex of the x-device-key request header; NULL for system calls and old clients.';

revoke all on function public.request_device_key() from public, anon, authenticated;

create or replace function public.guard_order_device() returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_uid uuid := auth.uid(); v_key text := public.request_device_key();
begin
  if tg_op = 'INSERT' then
    if new.car_owner_id = v_uid and new.owner_device_key is null then
      new.owner_device_key := v_key;
    end if;
    return new;
  end if;

  if new.provider_id is distinct from old.provider_id then
    new.provider_device_key := null;
  end if;

  if v_uid is null then return new; end if;

  if v_uid is distinct from old.car_owner_id and v_uid is distinct from old.provider_id then
    new.owner_device_key := old.owner_device_key;
    return new;
  end if;

  if v_uid = old.car_owner_id then
    if old.owner_device_key is not null and v_key is distinct from old.owner_device_key then
      raise exception 'ORDER_OTHER_DEVICE: order is managed from its creating device';
    end if;
    new.owner_device_key := old.owner_device_key;
    new.provider_device_key := old.provider_device_key;
    return new;
  end if;

  if new.provider_id is distinct from old.provider_id then
    new.owner_device_key := old.owner_device_key;
    return new;
  end if;

  if old.provider_device_key is null then
    new.provider_device_key := v_key;
  elsif v_key is distinct from old.provider_device_key then
    raise exception 'ORDER_OTHER_DEVICE: order is managed from another provider device';
  else
    new.provider_device_key := old.provider_device_key;
  end if;
  new.owner_device_key := old.owner_device_key;
  return new;
end; $fn$;

comment on function public.guard_order_device() is 'Trigger-only: binds orders to the creating owner device and the first-acting provider device; rejects any later mutation from a different device (ORDER_OTHER_DEVICE).';

revoke all on function public.guard_order_device() from public, anon, authenticated;

create or replace function public.guard_price_revision_device() returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_uid uuid := auth.uid(); v_key text := public.request_device_key(); v_provider uuid; v_bound text;
begin
  if v_uid is null then return new; end if;
  select o.provider_id, o.provider_device_key into v_provider, v_bound from public.orders o where o.id = new.order_id;
  if v_uid = v_provider and v_bound is not null and v_key is distinct from v_bound then
    raise exception 'ORDER_OTHER_DEVICE: order is managed from another provider device';
  end if;
  return new;
end; $fn$;

revoke all on function public.guard_price_revision_device() from public, anon, authenticated;

create or replace function public.guard_owner_location_device() returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_bound text;
begin
  select o.owner_device_key into v_bound from public.orders o where o.id = new.order_id;
  if v_bound is not null and public.request_device_key() is distinct from v_bound then
    return null;
  end if;
  return new;
end; $fn$;

revoke all on function public.guard_owner_location_device() from public, anon, authenticated;

create or replace function public.guard_provider_location_device() returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_bound text;
begin
  select o.provider_device_key into v_bound from public.orders o where o.id = new.order_id;
  if v_bound is not null and public.request_device_key() is distinct from v_bound then
    return null;
  end if;
  return new;
end; $fn$;

revoke all on function public.guard_provider_location_device() from public, anon, authenticated;

create or replace function public.order_device_control(p_order_id uuid) returns text language plpgsql security definer set search_path='' as $fn$
declare v_uid uuid := auth.uid(); v_key text := public.request_device_key(); v_owner uuid; v_provider uuid; v_owner_key text; v_provider_key text;
begin
  if v_uid is null then raise exception 'NOT_AUTHENTICATED'; end if;
  select car_owner_id, provider_id, owner_device_key, provider_device_key into v_owner, v_provider, v_owner_key, v_provider_key from public.orders where id = p_order_id;
  if not found then return 'none'; end if;
  if v_uid = v_owner then
    if v_owner_key is null then return 'unbound'; end if;
    return case when v_key is not distinct from v_owner_key then 'mine' else 'other' end;
  end if;
  if v_uid = v_provider then
    if v_provider_key is null then return 'unbound'; end if;
    return case when v_key is not distinct from v_provider_key then 'mine' else 'other' end;
  end if;
  return 'none';
end; $fn$;

revoke all on function public.order_device_control(uuid) from public, anon;
grant execute on function public.order_device_control(uuid) to authenticated;

drop trigger if exists trg_orders_guard_device on public.orders;
create trigger trg_orders_guard_device before insert or update on public.orders for each row execute function public.guard_order_device();

drop trigger if exists trg_price_revisions_guard_device on public.order_price_revisions;
create trigger trg_price_revisions_guard_device before insert on public.order_price_revisions for each row execute function public.guard_price_revision_device();

drop trigger if exists trg_owner_location_guard_device on public.order_live_locations;
create trigger trg_owner_location_guard_device before insert or update on public.order_live_locations for each row execute function public.guard_owner_location_device();

drop trigger if exists trg_provider_location_guard_device on public.order_provider_locations;
create trigger trg_provider_location_guard_device before insert or update on public.order_provider_locations for each row execute function public.guard_provider_location_device();

create or replace function public.register_device_token(
  p_token text,
  p_device_id text,
  p_platform text default 'android'
)
returns void language plpgsql security definer set search_path='' as $fn$
declare
  v_uid      uuid := auth.uid();
  v_token    text := nullif(btrim(coalesce(p_token, '')), '');
  v_device   text := nullif(btrim(coalesce(p_device_id, '')), '');
  v_platform text := lower(btrim(coalesce(p_platform, 'android')));
  v_is_new   boolean;
  v_has_other boolean;
begin
  if v_uid is null then raise exception 'register_device_token: no session'; end if;
  if v_token is null or length(v_token) < 20 or length(v_token) > 4096 then
    raise exception 'register_device_token: token length out of range';
  end if;
  if v_device is null or length(v_device) < 8 or length(v_device) > 128 then
    raise exception 'register_device_token: device_id length out of range';
  end if;
  if v_platform not in ('android', 'ios', 'web') then v_platform := 'android'; end if;

  select not exists (select 1 from public.device_tokens where user_id = v_uid and device_id = v_device),
         exists (select 1 from public.device_tokens where user_id = v_uid and device_id <> v_device)
    into v_is_new, v_has_other;

  insert into public.device_tokens (user_id, device_id, token, platform, last_seen_at)
  values (v_uid, v_device, v_token, v_platform, now())
  on conflict (user_id, device_id) do update
    set token = excluded.token, platform = excluded.platform, last_seen_at = now();

  delete from public.device_tokens where device_id = v_device and user_id <> v_uid;
  delete from public.device_tokens where user_id = v_uid and token = v_token and device_id <> v_device;

  with keep as (
    select device_id from public.device_tokens where user_id = v_uid
    order by last_seen_at desc, device_id limit 5
  )
  delete from public.device_tokens dt where dt.user_id = v_uid and dt.device_id not in (select device_id from keep);

  if v_is_new and v_has_other then
    if not exists (
      select 1 from public.notifications
       where user_id = v_uid and type = 'new_device_login'
         and created_at > now() - interval '1 hour'
    ) then
      insert into public.notifications (user_id, type, metadata)
      values (v_uid, 'new_device_login', jsonb_build_object('platform', v_platform));
    end if;
  end if;
end; $fn$;

comment on function public.register_device_token(text, text, text) is 'Upserts the (user, device) push token and emits a new_device_login notification when an account with other devices signs in from a new one (max one per hour).';
