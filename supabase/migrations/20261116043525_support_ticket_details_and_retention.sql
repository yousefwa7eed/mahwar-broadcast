-- =============================================================================
-- Applied to the live project as migration version 20261116043525.
--
-- بند 24: تفاصيل تذكرة الدعم + احتفاظ 10 أيام بعد رد الأدمن
--
-- 1) get_my_support_tickets: نفس التوقيع، ويضيف attachment_path وstatus
--    وreplied_at/updated_at حتى تفتح القائمة بطاقات لا صفوفًا نصية.
-- 2) get_my_support_ticket(p_id): صفّ واحد لصاحبه وحده — شاشة التفاصيل
--    تعرض نص المستخدم، المرفق، رد الأدمن، الحالة، والتوقيتات.
-- 3) cleanup_old_support_tickets(): تحذف التذاكر التي مضى 10 أيام على رد
--    الأدمن عليها؛ وما زالت بلا رد لا تُحذف أبدًا (قرار المالك 2026-11-16:
--    10 أيام فرصة للمستخدم يرى الرد قبل الحذف التلقائي). تُحذف ملفات
--    Storage المرتبطة في نفس المعاملة (سياسة protect_delete تتطلب
--    storage.allow_delete_query حتى لا تُحذف مباشرة بالخطأ).
-- =============================================================================

begin;

-- توسيع RETURNS TABLE يتطلب إعادة إنشاء؛ ولا يستدعيها العميل إلا في قائمة
-- «تذاكراتي» فالقطع لحظي داخل هذه المعاملة.
drop function if exists public.get_my_support_tickets(integer, integer);

create function public.get_my_support_tickets(
  p_limit integer default 20,
  p_offset integer default 0
)
returns table (
  id uuid,
  kind text,
  category text,
  subject text,
  body text,
  status text,
  attachment_path text,
  reply_body text,
  replied_at timestamptz,
  updated_at timestamptz,
  created_at timestamptz,
  total_count bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_uid    uuid := auth.uid();
  v_limit  int := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_offset int := greatest(coalesce(p_offset, 0), 0);
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  return query
  select t.id, t.kind, t.category, t.subject, t.body, t.status,
         t.attachment_path, t.reply_body, t.replied_at, t.updated_at,
         t.created_at,
         count(*) over () as total_count
  from public.support_tickets t
  where t.user_id = v_uid
  order by t.created_at desc, t.id desc
  limit v_limit offset v_offset;
end;
$function$;

revoke all on function public.get_my_support_tickets(integer, integer)
  from public, anon;
grant execute on function public.get_my_support_tickets(integer, integer)
  to authenticated;

create or replace function public.get_my_support_ticket(p_id uuid)
returns table (
  id uuid,
  kind text,
  category text,
  subject text,
  body text,
  status text,
  attachment_path text,
  reply_body text,
  replied_at timestamptz,
  created_at timestamptz,
  updated_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  if not exists (
    select 1 from public.support_tickets t
    where t.id = p_id and t.user_id = v_uid
  ) then
    raise exception 'SUPPORT_TICKET_NOT_FOUND';
  end if;

  return query
  select t.id, t.kind, t.category, t.subject, t.body, t.status,
         t.attachment_path, t.reply_body, t.replied_at, t.created_at,
         t.updated_at
  from public.support_tickets t
  where t.id = p_id and t.user_id = v_uid;
end;
$function$;

revoke all on function public.get_my_support_ticket(uuid) from public, anon;
grant execute on function public.get_my_support_ticket(uuid) to authenticated;

-- احتفاظ: لا يمسّ التذاكر بلا رد أبدًا.
create or replace function public.cleanup_old_support_tickets()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_paths text[];
  v_count integer := 0;
begin
  select coalesce(
           array_agg(t.attachment_path) filter (where t.attachment_path is not null),
           array[]::text[]
         )
    into v_paths
  from public.support_tickets t
  where t.replied_at is not null
    and t.replied_at <= now() - interval '10 days';

  delete from public.support_tickets t
  where t.replied_at is not null
    and t.replied_at <= now() - interval '10 days';
  get diagnostics v_count = row_count;

  if v_count > 0 and cardinality(v_paths) > 0 then
    -- حذف ملفات البكت في نفس المعاملة: لا صف تذكرة بلا ملف، ولا ملف يتيم.
    perform set_config('storage.allow_delete_query', 'true', true);
    delete from storage.objects o
    where o.bucket_id = 'support-attachments'
      and o.name = any (v_paths);
  end if;

  return v_count;
end;
$function$;

-- دالة كرون فقط: لا تُستدعى من أي عميل.
revoke execute on function public.cleanup_old_support_tickets()
  from public, anon, authenticated;

select cron.schedule(
  'cleanup-old-support-tickets',
  '15 2 * * *',
  'select public.cleanup_old_support_tickets();'
);

commit;
