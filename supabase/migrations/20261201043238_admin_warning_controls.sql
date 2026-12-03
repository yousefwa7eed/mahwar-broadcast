-- =============================================================================
-- مركز التحكم — التحكم في تحذيرات الحساب (حذف / توجيه مباشر)
--
-- كانت التحذيرات تُنشأ تلقائيًا فقط عند تأكيد بلاغ (admin_decide_report)،
-- ولا وسيلة لحذفها أو إضافة تحذير يدوي لمزوّد/عميل من اللوحة.
--
--   ١) admin_delete_warning — حذف نهائي لأي تحذير، مع أرشفة نسخته كاملة
--      (التصنيف، النص، البلاغ المرتبط، مصدره، تاريخه) في admin_audit_log
--      قبل الحذف. الحذف يزيله من قسم التحذيرات في بروفايل المستخدم وعلى
--      كل العدّادات المستمدة من account_warnings.
--   ٢) admin_issue_warning — توجيه تحذير يدوي لأي مستخدم (مزوّد أو عميل):
--      يُسجَّل في account_warnings بنفس تصنيفات البلاغات، ويُرسل إشعار
--      account_warning بنص الإدارة نفسه (metadata.note — التطبيق والـ push
--      كلاهما يقرأه)، ويُسجَّل في سجل التدقيق.
--
-- أمنيًا: الاثنان SECURITY DEFINER + assert_admin (aal2)، والتنفيذ ممنوع
-- على anon — الحارس الحقيقي داخل الدالة نفسها.
-- =============================================================================

-- 1) حذف نهائي لأي تحذير مع أرشفة
create or replace function public.admin_delete_warning(
  p_warning_id uuid,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_admin   uuid := auth.uid();
  v_note    text := nullif(btrim(coalesce(p_note, '')), '');
  v_warning public.account_warnings%rowtype;
begin
  perform public.assert_admin();

  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;

  select * into v_warning
  from public.account_warnings w
  where w.id = p_warning_id
  for update;

  if not found then
    raise exception 'WARNING_NOT_FOUND';
  end if;

  -- الأرشفة قبل الحذف: الدليل يبقى في السجل بعد اختفاء التحذير من التطبيق.
  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    v_admin,
    'warning_deleted',
    v_warning.user_id,
    jsonb_build_object(
      'warning_id',         v_warning.id,
      'category',           v_warning.category,
      'message',            v_warning.message,
      'report_id',          v_warning.report_id,
      'issued_by',          v_warning.issued_by,
      'warning_created_at', v_warning.created_at,
      'note',               v_note
    )
  );

  delete from public.account_warnings where id = p_warning_id;
end;
$function$;

revoke all on function public.admin_delete_warning(uuid, text) from public;
revoke all on function public.admin_delete_warning(uuid, text) from anon;
grant execute on function public.admin_delete_warning(uuid, text)
  to authenticated, service_role;

-- 2) توجيه تحذير يدوي لأي مستخدم
create or replace function public.admin_issue_warning(
  p_user_id uuid,
  p_category text,
  p_message text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_admin    uuid := auth.uid();
  v_category text := lower(btrim(coalesce(p_category, '')));
  v_message  text := nullif(btrim(coalesce(p_message, '')), '');
  v_warning  uuid;
begin
  perform public.assert_admin();

  if v_category not in ('no_show', 'price_mismatch', 'wrong_service',
                        'rude', 'safety', 'fraud', 'other') then
    raise exception 'INVALID_WARNING_CATEGORY';
  end if;
  if v_message is null or char_length(v_message) < 3 then
    raise exception 'WARNING_MESSAGE_REQUIRED';
  end if;
  if char_length(v_message) > 500 then
    raise exception 'WARNING_MESSAGE_TOO_LONG';
  end if;

  if not exists (select 1 from public.profiles p where p.id = p_user_id) then
    raise exception 'USER_NOT_FOUND';
  end if;

  insert into public.account_warnings (user_id, category, message, issued_by)
  values (p_user_id, v_category, v_message, v_admin)
  returning id into v_warning;

  -- نفس عقد admin_decide_report: النص في body و note معًا، والعميلان
  -- (التطبيق والـ push) يقرآن note.
  insert into public.notifications (user_id, type, metadata)
  values (
    p_user_id,
    'account_warning',
    jsonb_build_object(
      'title',    'تحذير من إدارة محور',
      'body',     v_message,
      'note',     v_message,
      'category', v_category
    )
  );

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    v_admin,
    'issue_warning',
    p_user_id,
    jsonb_build_object(
      'warning_id', v_warning,
      'category',   v_category,
      'message',    v_message
    )
  );

  return jsonb_build_object('warning_id', v_warning, 'category', v_category);
end;
$function$;

revoke all on function public.admin_issue_warning(uuid, text, text) from public;
revoke all on function public.admin_issue_warning(uuid, text, text) from anon;
grant execute on function public.admin_issue_warning(uuid, text, text)
  to authenticated, service_role;
