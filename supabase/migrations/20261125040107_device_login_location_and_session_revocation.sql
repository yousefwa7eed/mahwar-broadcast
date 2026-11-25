-- ═══════════════════════════════════════════════════════════════════════════
-- device_login_location_and_session_revocation
-- (applied as 20261125040107)
--
-- المشكلة: إشعار «دخول من جهاز جديد» كان بلا أي تفصيل يمكن التصرف به:
--   • لا يعرف صاحب الحساب مكان الدخول ولا معرّف الجهاز، فلا يستطيع إثبات
--     أن الدخول ليس له.
--   • لا توجد وسيلة لإنهاء جلسة الجهاز الدخيل من التطبيق، بل حتى إنهاء
--     الجلسة من الخادم لم تكن مرتبطة بالجهاز (profiles.session_revoked_at
--     تُنهي كل الجلسات ولا تفرّق بين الأجهزة).
--   • الجهاز الجديد نفسه كان يستقبل إشعار الدخول الخاص به، بنص افتراضي
--     («يوجد تحديث جديد لتطبيق محور») لأن metadata كانت تحمل platform فقط.
--
-- الحل:
--   • register_device_token v2: تقبل موقعًا اختياريًا (p_lat/p_lng) وتخزّنه
--     في metadata الإشعار مع device_id — الخريطة في شاشة التفاصيل تُرسم من
--     هذا، وفلتر الإيدج يستبعد توكن الجهاز الذي أنشأ الحدث.
--   • device_revocations: سجل إبطال «مقيّد بالجهاز» بدل إبطال كل الجلسات
--     (سجل profiles.session_revoked_at يبقى لحظر الحساب كما هو).
--   • revoke_device_session: صاحب الحساب يُنهي جلسة جهاز آخر يعرفه من
--     الإشعار؛ يُسجَّل الإبطال ويُحذف توكن الجهاز فيتوقف الدفع له فورًا.
--   • my_device_revoked_at: الجهاز يسأل عن إبطاله هو فقط — لا يستطيع سؤال
--     عن أجهزة حساب آخر (auth.uid() مقيّد داخل الدالة).
--
-- القيود الأمنية المتعمّدة:
--   • device_revocations مثل device_tokens: RLS مفعّل + FORCE، صفر سياسات،
--     ولا صلاحيات لـ anon/authenticated — الوصول عبر SECURITY DEFINER فقط.
--   • الإبطال لا ينطبق إلا على الجلسات التي بدأت قبله (مقارنة revoked_at
--     بـ last_sign_in_at على العميل عبر isRevocationSignalForSession):
--     إعادة الدخول الشرعية بعد الإبطال تبقى صالحة، فلا يُقفل المستخدم خارج
--     حسابه أبدًا، ولا يستطيع جهاز مسروق الاستمرار بعد تغيير كلمة السر.
--   • DEVICE_SELF: لا يمكن إبطال الجهاز الحالي (حماية من سوء الاستخدام
--     وإلا انتهت جلسة مُدخل الإبطال نفسه).
--   • الموقع تفصيل عرض فقط: قيم خارج النطاق تُهمَل بصمت ولا تمنع تسجيل
--     التوكن — فقدان الموقع لا يجوز أن يعطّل تسليم الإشعارات.
--   • الإبطال idempotent: تكراره يحدّث revoked_at بدل رفع خطأ، حتى لا يفشل
--     زر في الواجهة بعد نجاح العملية.
--
-- التوافق: تُسقَط نسخة register_device_token(text, text, text) وتُعاد بنفس
-- الاسم مع معاملات إضافية لها defaults — العملاء القدامى الذين ينادونها
-- بثلاثة معاملات فقط يستمرون في العمل بلا تغيير.
--
-- التحقق بعد التطبيق (على الحي): النسخة 20261125040107 ظهرت في
-- supabase_migrations.schema_migrations، وبقيت نسخة واحدة فقط من
-- register_device_token بخمسة معاملات، والدالتان الجديدتان SECURITY DEFINER
-- مع search_path = ''.
-- ═══════════════════════════════════════════════════════════════════════════

-- 1) سجل إبطال الجلسات مقيّدًا بجهاز بعينه.
create table if not exists public.device_revocations (
  user_id uuid not null references auth.users(id) on delete cascade,
  device_id text not null,
  -- الجهاز الذي نفّذ الإبطال (تشخيصي فقط، لا يدخل في أي قرار).
  revoked_by_device text,
  revoked_at timestamptz not null default now(),
  primary key (user_id, device_id)
);

alter table public.device_revocations enable row level security;
alter table public.device_revocations force row level security;
revoke all on table public.device_revocations from public, anon, authenticated;
grant select, delete on table public.device_revocations to service_role;

comment on table public.device_revocations is 'Per-device session revocations. A session started after revoked_at is legitimate (timestamp rule on the client). Reachable only through SECURITY DEFINER functions.';

-- 2) إشارة الإبطال للجهاز الذي يسأل عنها (وجهة الـ polling في AuthCubit).
create or replace function public.my_device_revoked_at(p_device_id text)
returns timestamptz
language sql
stable
security definer
set search_path to ''
as $fn$
  select dr.revoked_at
    from public.device_revocations dr
   where dr.user_id = auth.uid()
     and dr.device_id = nullif(btrim(coalesce(p_device_id, '')), '')
   limit 1;
$fn$;

comment on function public.my_device_revoked_at(text) is 'revoked_at for (auth.uid(), p_device_id), or NULL. Scoped to the caller — cannot read another account''s signals.';
revoke all on function public.my_device_revoked_at(text) from public, anon;
grant execute on function public.my_device_revoked_at(text) to authenticated;

-- 3) إنهاء جلسة جهاز آخر من جهاز المستخدم الحالي.
create or replace function public.revoke_device_session(
  p_device_id text,
  p_my_device_id text default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $fn$
declare
  v_uid    uuid := auth.uid();
  v_device text := nullif(btrim(coalesce(p_device_id, '')), '');
  v_mine   text := nullif(btrim(coalesce(p_my_device_id, '')), '');
  v_known  boolean;
begin
  if v_uid is null then
    raise exception 'revoke_device_session: no session';
  end if;
  if v_device is null or length(v_device) < 8 or length(v_device) > 128 then
    raise exception 'DEVICE_NOT_FOUND: device not found';
  end if;
  if v_mine is not null and v_mine = v_device then
    raise exception 'DEVICE_SELF: cannot revoke the current device';
  end if;

  -- الجهاز معروف للحساب إذا كان له توكن مسجّل أو سبق إبطاله (idempotent).
  select exists (select 1 from public.device_tokens
                  where user_id = v_uid and device_id = v_device)
      or exists (select 1 from public.device_revocations
                  where user_id = v_uid and device_id = v_device)
    into v_known;
  if not v_known then
    raise exception 'DEVICE_NOT_FOUND: device not found';
  end if;

  insert into public.device_revocations (user_id, device_id, revoked_by_device, revoked_at)
  values (v_uid, v_device, v_mine, now())
  on conflict (user_id, device_id) do update
    set revoked_at = now(),
        revoked_by_device = excluded.revoked_by_device;

  -- إيقاف الدفع لهذا الجهاز فورًا. الجهاز الملغى لا يعيد التسجيل إلا بجلسة
  -- سارية، وpolling الإبطال ينهي جلسته خلال دقائق.
  delete from public.device_tokens where user_id = v_uid and device_id = v_device;
end;
$fn$;

comment on function public.revoke_device_session(text, text) is 'Revokes another device of the caller: records the signal and drops its push token. DEVICE_SELF / DEVICE_NOT_FOUND; idempotent.';
revoke all on function public.revoke_device_session(text, text) from public, anon;
grant execute on function public.revoke_device_session(text, text) to authenticated;

-- 4) register_device_token v2: نفس النسخة الحية + معرّف الجهاز والموقع في
--    metadata الإشعار. تُسقَط النسخة القديمة أولًا لتفادي غموض الاستدعاء
--    (3 معاملات تطابق النسختين معًا بفضل الـ defaults).
drop function if exists public.register_device_token(text, text, text);

create function public.register_device_token(
  p_token text,
  p_device_id text,
  p_platform text default 'android',
  p_lat double precision default null,
  p_lng double precision default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $fn$
declare
  v_uid       uuid := auth.uid();
  v_token     text := nullif(btrim(coalesce(p_token, '')), '');
  v_device    text := nullif(btrim(coalesce(p_device_id, '')), '');
  v_platform  text := lower(btrim(coalesce(p_platform, 'android')));
  v_lat       double precision;
  v_lng       double precision;
  v_is_new    boolean;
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

  -- الموقع اختياري وتفصيل عرض فقط: خارج النطاق (أو NaN) يُهمَل بصمت.
  if p_lat is not null and p_lng is not null
     and p_lat between -90 and 90 and p_lng between -180 and 180 then
    v_lat := round(p_lat::numeric, 5)::double precision;
    v_lng := round(p_lng::numeric, 5)::double precision;
  end if;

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
      -- device_id إجباري: عليه يعتمد فلتر الإيدج (لا دفع لجهاز الحدث نفسه)
      -- وزر «تسجيل خروج الجهاز» في شاشة التفاصيل.
      insert into public.notifications (user_id, type, metadata)
      values (
        v_uid,
        'new_device_login',
        jsonb_build_object('platform', v_platform, 'device_id', v_device)
          || case
               when v_lat is not null and v_lng is not null
               then jsonb_build_object('lat', v_lat, 'lng', v_lng)
               else '{}'::jsonb
             end
      );
    end if;
  end if;
end;
$fn$;

comment on function public.register_device_token(text, text, text, double precision, double precision) is 'Registers the push token for (auth.uid(), p_device_id); on a new device creates one new_device_login notification per hour with metadata {platform, device_id, lat?, lng?}.';
revoke all on function public.register_device_token(text, text, text, double precision, double precision) from public, anon;
grant execute on function public.register_device_token(text, text, text, double precision, double precision) to authenticated;
