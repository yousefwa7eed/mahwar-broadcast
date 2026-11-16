-- =============================================================================
-- Applied to the live project as migration version 20261116033154 (verified:
-- index device_tokens_device_idx exists and register_device_token's body now
-- contains the cross-account cleanup).
--
-- بند 13: جهاز واحد لحساب واحد — إيقاف تسريب إشعارات حساب آخر
--
-- المشكلة: صفّ (الحساب، الجهاز) في device_tokens كان يبقى بعد الخروج عمدًا،
-- فجهاز بدّل حساباته يحمل صفّين بنفس التوكن، والخادم يرسل لحسابين على جهاز
-- واحد: مستخدمٌ يقرأ تنبيهات حساب سابق. (قياس قبل الهجرة: جهازان على اللايف
-- لكل منهما حسابان نشطان بنفس التوكن.)
--
-- القرار (2026-11-16): عند تسجيل دخول حساب جديد على نفس device_id تُحذف صفوف
-- بقية الحسابات. المزوّد الخارج يبقى مغطًّى بـ SMS خلال نافذة السماح بالساعتين
-- (مسارها لا يقرأ هذا الجدول)، لكنه لا يستقبل Push على هذا الجهاز حتى يسجّل
-- دخولاً من جديد.
--
-- التوقيع لم يتغيّر: العميل لا يحتاج أي تعديل. الصلاحيات القائمة محفوظة لأن
-- create or replace لا يمسّها.
-- =============================================================================

-- فهرس لمسار الحذف الجديد: البحث بـ device_id وحده (المفتاح الحالي
-- (user_id, device_id) لا يخدمه).
create index if not exists device_tokens_device_idx
  on public.device_tokens (device_id);

-- نفس جسم الدالة الحالي على اللايف + حذف صفوف بقية الحسابات لنفس الجهاز.
create or replace function public.register_device_token(
  p_token text,
  p_device_id text,
  p_platform text default 'android'
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid      uuid := auth.uid();
  v_token    text := nullif(btrim(coalesce(p_token, '')), '');
  v_device   text := nullif(btrim(coalesce(p_device_id, '')), '');
  v_platform text := lower(btrim(coalesce(p_platform, 'android')));
begin
  -- الهوية من الجلسة وحدها، أبداً من معامل: لا يمكن تسجيل توكن لحساب آخر،
  -- وهذا ما يمنع تحويل إشعارات ضحية إلى جهاز المهاجم.
  if v_uid is null then
    raise exception 'register_device_token: no session';
  end if;

  -- تحقّق شكلي رخيص يوقف القمامة قبل أن تستقر في الجدول. الرسائل بلا بادئة
  -- «CODE:» عن قصد: هذا المسار لا يُعرض للمستخدم إطلاقاً (العميل يبتلع الخطأ
  -- ويكمل حتى لا يفشل تسجيل الدخول بسبب الدفع)، فلا مفتاح ترجمة له.
  if v_token is null or length(v_token) < 20 or length(v_token) > 4096 then
    raise exception 'register_device_token: token length out of range';
  end if;
  if v_device is null or length(v_device) < 8 or length(v_device) > 128 then
    raise exception 'register_device_token: device_id length out of range';
  end if;
  if v_platform not in ('android', 'ios', 'web') then
    v_platform := 'android';
  end if;

  insert into public.device_tokens (user_id, device_id, token, platform, last_seen_at)
  values (v_uid, v_device, v_token, v_platform, now())
  on conflict (user_id, device_id) do update
    set token        = excluded.token,
        platform     = excluded.platform,
        last_seen_at = now();

  -- جهاز واحد لحساب واحد: صفوف بقية الحسابات لنفس الجهاز تُحذف عند دخول هذا
  -- الحساب. الإدراج أولاً حتى لا يُحذف صفّ الحساب الحالي بحال كان موجوداً.
  delete from public.device_tokens
   where device_id = v_device
     and user_id <> v_uid;

  -- نفس التوكن تحت device_id آخر لنفس المستخدم = تثبيت سابق أو محو التخزين
  -- الآمن. نُبقي الصف الحي وحده حتى لا نرسل إشعاراً واحداً مرتين للجهاز نفسه.
  delete from public.device_tokens
   where user_id   = v_uid
     and token     = v_token
     and device_id <> v_device;

  -- سقف دفاعي: الـ RPC عام يستدعيه أي مستخدم مسجّل، فبدون سقف يمكن تضخيم
  -- الجدول (ومعه تكلفة و زمن الدفع) بتمرير device_id عشوائية. نُبقي أحدث 5.
  with keep as (
    select device_id
      from public.device_tokens
     where user_id = v_uid
     order by last_seen_at desc, device_id
     limit 5
  )
  delete from public.device_tokens dt
   where dt.user_id   = v_uid
     and dt.device_id not in (select device_id from keep);
end;
$function$;

-- =============================================================================
-- Verification (run in a transaction and roll back):
--
--   begin;
--   -- جهاز عليه حسابان الآن؛ محاكاة دخول الحساب الثاني:
--   select device_id, count(*) from public.device_tokens
--    where device_id = '<device>' group by device_id;   -- 2 قبل، 1 بعد
--   rollback;
-- =============================================================================
