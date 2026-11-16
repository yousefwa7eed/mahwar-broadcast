-- =============================================================================
-- Applied to the live project as migration version 20261116043452.
--
-- بند 23: إشعار المستخدم عند رد الأدمن على تذكرة الدعم
--
-- المشكلة: الأدمن يرد على التذكرة في لوحة التحكم، والمستخدم لا يعلم إلا
-- لو فتح «تذاكراتي» صدفة. الحل: رد الأدمن يُدرج صفًا في notifications بنوع
-- support_reply، والمشغّل القائم notify_push يرسله Push تلقائيًا (لا قناة
-- جديدة ولا تغيير في العميل هنا).
--
-- التوقيع لم يتغيّر (p_ticket_id, p_reply_body): لوحة الأدمن لا تحتاج تعديلًا.
-- metadata.preview نصّ مختصر (120 حرفًا) يكفي للبطاقة ولا يزحم شريط الحالة.
-- =============================================================================

create or replace function public.admin_reply_support_ticket(
  p_ticket_id uuid,
  p_reply_body text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_body   text := btrim(coalesce(p_reply_body, ''));
  v_ticket public.support_tickets;
begin
  perform public.assert_admin();

  if char_length(v_body) < 2 or char_length(v_body) > 4000 then
    raise exception 'SUPPORT_INVALID_BODY';
  end if;

  select * into v_ticket
  from public.support_tickets t
  where t.id = p_ticket_id;

  if v_ticket.id is null then
    raise exception 'SUPPORT_TICKET_NOT_FOUND';
  end if;
  if v_ticket.status = 'closed' then
    raise exception 'SUPPORT_TICKET_CLOSED';
  end if;

  update public.support_tickets
  set reply_body = v_body,
      status     = 'replied',
      replied_by = auth.uid(),
      replied_at = now(),
      updated_at = now()
  where id = p_ticket_id;

  -- إشعار صاحب التذكرة وحده. user_id من صفّ التذكرة لا من معامل — لا يمكن
  -- توجيه إشعار رد إلى حساب آخر.
  insert into public.notifications (user_id, type, metadata)
  values (
    v_ticket.user_id,
    'support_reply',
    jsonb_build_object(
      'ticket_id', v_ticket.id,
      'subject', v_ticket.subject,
      'preview', left(v_body, 120)
    )
  );
end;
$function$;
