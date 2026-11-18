-- ============================================================================
-- أسباب الحظر بين المستخدمين (بند 1)
--
-- المالك (2026-11-17): «اقتراح أسباب حظر المستخدم للمزوّد أو العكس، ويظهر لي
-- في اللوحة».
--
-- التصميم:
--   * السبب **اختياري** — الحظر نفسه هو القرار، والسبب بيانات للتحليل فقط.
--     لا نمنع مستخدمًا من حماية نفسه لأنه مش عارف يوصف اللي حصل.
--   * القائمة مشتركة الاتجاه (blocker → blocked) لأن `block_user` عام: نفس
--     الأسباب تصلح لصاحب سيارة يحظر مزوّدًا أو العكس، وقيمها محايدة.
--   * النص الحر ≤ 300 حرف (سطرين-تلاتة)، وبيظهر للإدارة بس.
--   * إعادة الحظر على حظر قائم لا تُنشئ صفًا جديدًا ولا تغيّر التاريخ — لكن
--     بتكمّل السبب لو الطرف كان حظر قبل كده من غير سبب.
--
-- ما يتغيّر في الواجهات:
--   * block_user(uuid) → block_user(uuid, text, text): المعاملات الجديدة لها
--     defaults، فالنسخة القديمة بتتشال بـ drop عشان PostgREST ما يبقاش عنده
--     overload ملتبس (PGRST203).
--   * admin_list_user_blocks: + reason_code, reason_text (نوع الصف اتغيّر →
--     drop ثم create).
-- ============================================================================

begin;

-- 1) أعمدة السبب
----------------------------------------------------------------------
alter table public.user_blocks
  add column if not exists reason_code text,
  add column if not exists reason_text text;

alter table public.user_blocks
  drop constraint if exists user_blocks_reason_code_check,
  drop constraint if exists user_blocks_reason_text_len,
  add constraint user_blocks_reason_code_check check (
    reason_code is null or reason_code in (
      'behavior',      -- تعامل غير لائق
      'no_show',       -- عدم حضور أو تأخير متكرر
      'price_dispute', -- خلاف على السعر
      'quality',       -- جودة شغل غير مرضية
      'spam',          -- إزعاج / رسائل أو مكالمات متكررة
      'safety',        -- خطر على السلامة
      'other'
    )
  ),
  add constraint user_blocks_reason_text_len check (
    reason_text is null
    or char_length(btrim(reason_text)) between 1 and 300
  );

comment on column public.user_blocks.reason_code is
  'سبب الحظر المقترح (اختياري) — للتحليل في لوحة الأدمن، لا يراه الطرف المحظور.';
comment on column public.user_blocks.reason_text is
  'تفاصيل حرة كتبها الحاظر (اختياري، ≤ 300 حرف) — تظهر للإدارة فقط.';

-- 2) block_user مع السبب
----------------------------------------------------------------------
drop function if exists public.block_user(uuid);

create function public.block_user(
  p_target      uuid,
  p_reason_code text default null,
  p_reason_text text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_code text := nullif(lower(btrim(coalesce(p_reason_code, ''))), '');
  v_text text := nullif(btrim(coalesce(p_reason_text, '')), '');
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if p_target is null then
    raise exception 'USER_NOT_FOUND';
  end if;
  if p_target = v_uid then
    raise exception 'CANNOT_BLOCK_SELF';
  end if;
  if not exists (select 1 from public.profiles pr where pr.id = p_target) then
    raise exception 'USER_NOT_FOUND';
  end if;

  if v_code is not null and v_code not in (
    'behavior', 'no_show', 'price_dispute', 'quality', 'spam', 'safety', 'other'
  ) then
    raise exception 'INVALID_BLOCK_REASON';
  end if;
  if v_text is not null and char_length(v_text) > 300 then
    raise exception 'BLOCK_REASON_TOO_LONG';
  end if;

  -- idempotent: إعادة الحظر لا تُخطئ ولا تُغيّر تاريخ الحظر.
  insert into public.user_blocks (blocker_id, blocked_id, reason_code, reason_text)
  values (v_uid, p_target, v_code, v_text)
  on conflict (blocker_id, blocked_id) do nothing;

  -- حظر قائم من غير سبب: نكمّله لو الإعادة جابت سببًا. القيم القديمة تفضل
  -- مقدَّمة — الإعادة ما تمسحش تفاصيل كتبها المستخدم قبل كده.
  if v_code is not null or v_text is not null then
    update public.user_blocks
       set reason_code = coalesce(reason_code, v_code),
           reason_text = coalesce(reason_text, v_text)
     where blocker_id = v_uid
       and blocked_id = p_target;
  end if;
end;
$$;

-- 3) لوحة الأدمن: السبب في نفس الصف
----------------------------------------------------------------------
drop function if exists public.admin_list_user_blocks(int, int);

create function public.admin_list_user_blocks(
  p_page      int default 1,
  p_page_size int default 25
)
returns table (
  blocker_id    uuid,
  blocker_name  text,
  blocker_phone text,
  blocked_id    uuid,
  blocked_name  text,
  blocked_phone text,
  workshop_name text,
  reason_code   text,
  reason_text   text,
  created_at    timestamptz,
  total_count   bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page int := greatest(coalesce(p_page, 1), 1);
  v_size int := least(greatest(coalesce(p_page_size, 25), 1), 100);
begin
  perform public.assert_admin();

  return query
  select ub.blocker_id,
         coalesce(nullif(btrim(bpf.full_name), ''), '')            as blocker_name,
         bpf.phone_number                                          as blocker_phone,
         ub.blocked_id,
         coalesce(nullif(btrim(dpf.full_name), ''), '')            as blocked_name,
         dpf.phone_number                                          as blocked_phone,
         pp.workshop_name,
         ub.reason_code,
         ub.reason_text,
         ub.created_at,
         count(*) over ()                                          as total_count
    from public.user_blocks ub
    join public.profiles bpf on bpf.id = ub.blocker_id
    join public.profiles dpf on dpf.id = ub.blocked_id
    left join public.public_provider_profiles pp on pp.provider_id = ub.blocked_id
   order by ub.created_at desc
   offset (v_page - 1) * v_size
   limit v_size;
end;
$$;

-- 4) الصلاحيات (الدالتان أعيد إنشاؤهما → الصلاحيات القديمة اتشالت معهما)
----------------------------------------------------------------------
revoke all on function public.block_user(uuid, text, text) from public, anon;
grant execute on function public.block_user(uuid, text, text) to authenticated;

revoke all on function public.admin_list_user_blocks(int, int)
  from public, anon, authenticated;
grant execute on function public.admin_list_user_blocks(int, int) to authenticated;

commit;

-- ============================================================================
-- التحقق بعد التطبيق:
--   select proname, pg_get_function_arguments(oid) from pg_proc
--    where proname in ('block_user','admin_list_user_blocks');
--     -> block_user(uuid, text DEFAULT NULL::text, text DEFAULT NULL::text)
--        admin_list_user_blocks(integer DEFAULT 1, integer DEFAULT 25)  فقط،
--        مفيش overload قديم.
--   select proname, proacl from pg_proc
--    where proname in ('block_user','admin_list_user_blocks');
--     -> authenticated موجود، anon غائب.
-- ============================================================================
