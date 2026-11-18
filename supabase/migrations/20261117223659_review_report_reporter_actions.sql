-- ============================================================================
-- بلاغات التقييمات: إضافة إجراءين على المبلّغ نفسه (warn_reporter / ban_reporter)
--
-- المالك (2026-11-17): «أقدر أحذر وأحظر الشاكي والمزوّد والمعلق» — البلاغ الكاذب
-- أو المتكرر بنيّة الإضرار لازم يكون له إجراء على صاحبه، مش بس على الطرف
-- اللي اتكتب عنه التعليق.
--
-- التوقيع ونوع الرجوع (jsonb) زي ما هما — create or replace كافية، والصلاحيات
-- بتفضل زي ما هي (ربط ACL بالدالة نفسها مش بالتعريف).
--
-- ملاحظة إشعار: لو الإجراء على المبلّغ، مش بنبعتله report_reviewed كمان —
-- إشعار التحذير نفسه هو الرسالة، و«تم اتخاذ إجراء على بلاغك» في الحالة دي
-- كلام متناقض.
--
-- التطبيق: نُفّذ مباشرة على المشروع الحي في 2026-11-17 22:36 UTC، فمفيش صف
-- في schema_migrations (لم يمر بـ apply_migration).
-- ============================================================================

create or replace function public.admin_handle_review_report(
  p_report_id  uuid,
  p_action     text,
  p_note       text    default null,
  p_block_days integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_report   public.review_reports%rowtype;
  v_rating   public.ratings%rowtype;
  v_action   text := lower(btrim(coalesce(p_action, '')));
  v_note     text := nullif(btrim(coalesce(p_note, '')), '');
  v_target   uuid;
  v_blocked  timestamptz;
  v_review_hidden boolean := false;
  v_warning  uuid;
begin
  perform public.assert_admin();

  if v_action not in ('dismiss', 'hide_review', 'warn_commenter', 'warn_provider',
                      'ban_commenter', 'ban_provider', 'warn_reporter', 'ban_reporter') then
    raise exception 'INVALID_REPORT_ACTION';
  end if;
  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;
  if v_action in ('ban_commenter', 'ban_provider', 'ban_reporter') then
    if p_block_days is null or p_block_days not in (1, 3, 7, 14, 30) then
      raise exception 'INVALID_DURATION';
    end if;
  elsif p_block_days is not null then
    raise exception 'INVALID_DURATION';
  end if;

  select * into v_report from public.review_reports where id = p_report_id for update;
  if v_report.id is null then
    raise exception 'REVIEW_REPORT_NOT_FOUND';
  end if;
  if v_report.status <> 'open' then
    raise exception 'REVIEW_REPORT_ALREADY_DECIDED';
  end if;

  select * into v_rating from public.ratings where id = v_report.rating_id;

  -- ── حذف التعليق: يخفيه عن العرض والمتوسط، ويقفل كل البلاغات المفتوحة عليه ──
  if v_action = 'hide_review' then
    update public.ratings
       set review_status     = 'rejected',
           counted_in_average = false,
           reviewed_by       = auth.uid(),
           reviewed_at       = now()
     where id = v_rating.id;
    v_review_hidden := true;

    -- أصحاب البلاغات التانية على نفس التعليق: يصلهم رد ويُقفل بلاغهم.
    insert into public.notifications (user_id, type, metadata)
    select x.reporter_id, 'report_reviewed',
           jsonb_build_object(
             'decision',  'confirmed',
             'report_id', x.id,
             'rating_id', v_rating.id
           )
      from public.review_reports x
     where x.rating_id = v_rating.id
       and x.status = 'open'
       and x.id <> v_report.id;

    update public.review_reports
       set status     = 'actioned',
           admin_note = coalesce(v_note, 'تعليق مخالف — تم حذفه'),
           decided_by = auth.uid(),
           decided_at = now()
     where rating_id = v_rating.id
       and status = 'open'
       and id <> v_report.id;

  -- ── تحذير صاحب التعليق ──
  elsif v_action = 'warn_commenter' then
    v_target := v_rating.user_id;

    insert into public.account_warnings (user_id, report_id, category, message, issued_by)
    values (
      v_target, null, 'other',
      coalesce(v_note,
        'تلقّيت تحذيرًا بسبب تعليق منشور على أحد المزوّدين خالف معايير الاستخدام. راجع المعايير والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'),
      auth.uid()
    )
    returning id into v_warning;

    insert into public.notifications (user_id, type, metadata)
    values (
      v_target,
      'account_warning',
      jsonb_build_object(
        'title',     'تحذير من إدارة محور',
        'body',      coalesce(v_note,
          'تلقّيت تحذيرًا بسبب تعليق منشور على أحد المزوّدين خالف معايير الاستخدام. راجع المعايير والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'),
        'note',      v_note,
        'category',  'other',
        'report_id', v_report.id
      )
    );

  -- ── تحذير المزوّد ──
  elsif v_action = 'warn_provider' then
    v_target := v_rating.provider_id;

    insert into public.account_warnings (user_id, report_id, category, message, issued_by)
    values (
      v_target, null, 'other',
      coalesce(v_note,
        'تلقّيت تحذيرًا بسبب مخالفة معايير الاستخدام مرتبطة بتعليقات على ملفك. راجع المعايير والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'),
      auth.uid()
    )
    returning id into v_warning;

    insert into public.notifications (user_id, type, metadata)
    values (
      v_target,
      'account_warning',
      jsonb_build_object(
        'title',     'تحذير من إدارة محور',
        'body',      coalesce(v_note,
          'تلقّيت تحذيرًا بسبب مخالفة معايير الاستخدام مرتبطة بتعليقات على ملفك. راجع المعايير والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'),
        'note',      v_note,
        'category',  'other',
        'report_id', v_report.id
      )
    );

  -- ── تحذير المبلّغ (بلاغ كاذب/مكرر) ──
  elsif v_action = 'warn_reporter' then
    v_target := v_report.reporter_id;

    insert into public.account_warnings (user_id, report_id, category, message, issued_by)
    values (
      v_target, null, 'other',
      coalesce(v_note,
        'تلقّيت تحذيرًا بسبب بلاغ تبيّن أنه غير صحيح أو مكرر. البلاغات تُراجع بشريًا؛ الاستخدام المسيء لزر الإبلاغ قد يؤدي إلى حظر الحساب.'),
      auth.uid()
    )
    returning id into v_warning;

    insert into public.notifications (user_id, type, metadata)
    values (
      v_target,
      'account_warning',
      jsonb_build_object(
        'title',     'تحذير من إدارة محور',
        'body',      coalesce(v_note,
          'تلقّيت تحذيرًا بسبب بلاغ تبيّن أنه غير صحيح أو مكرر. البلاغات تُراجع بشريًا؛ الاستخدام المسيء لزر الإبلاغ قد يؤدي إلى حظر الحساب.'),
        'note',      v_note,
        'category',  'other',
        'report_id', v_report.id
      )
    );

  -- ── حظر أحد الأطراف الثلاثة ──
  elsif v_action in ('ban_commenter', 'ban_provider', 'ban_reporter') then
    v_target := case
                  when v_action = 'ban_commenter' then v_rating.user_id
                  when v_action = 'ban_provider'  then v_rating.provider_id
                  else v_report.reporter_id
                end;

    v_blocked := public.admin_ban_user(
      v_target,
      coalesce(v_note, 'مخالفة معايير الاستخدام في تعليق على ملف مزوّد'),
      p_block_days
    );
  end if;

  -- ── قفل البلاغ ──
  update public.review_reports
     set status     = case when v_action = 'dismiss' then 'dismissed' else 'actioned' end,
         admin_note = v_note,
         decided_by = auth.uid(),
         decided_at = now()
   where id = v_report.id;

  -- رد على المبلّغ — إلا لو الإجراء نفسه كان عليه.
  if v_action not in ('warn_reporter', 'ban_reporter') then
    insert into public.notifications (user_id, type, metadata)
    values (
      v_report.reporter_id,
      'report_reviewed',
      jsonb_build_object(
        'decision',  case when v_action = 'dismiss' then 'dismissed' else 'confirmed' end,
        'report_id', v_report.id,
        'rating_id', v_rating.id
      )
    );
  end if;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    auth.uid(),
    'handle_review_report',
    v_target,
    jsonb_build_object(
      'report_id',     v_report.id,
      'rating_id',     v_rating.id,
      'provider_id',   v_rating.provider_id,
      'commenter_id',  v_rating.user_id,
      'reporter_id',   v_report.reporter_id,
      'action',        v_action,
      'note',          v_note,
      'block_days',    p_block_days,
      'blocked_until', v_blocked,
      'warning_id',    v_warning,
      'review_hidden', v_review_hidden
    )
  );

  return jsonb_build_object(
    'report_id',      v_report.id,
    'rating_id',      v_rating.id,
    'action',         v_action,
    'status',         case when v_action = 'dismiss' then 'dismissed' else 'actioned' end,
    'target_user_id', v_target,
    'blocked_until',  v_blocked,
    'warning_id',     v_warning,
    'review_hidden',  v_review_hidden
  );
end;
$$;

-- التحقق بعد التطبيق:
--   select proacl from pg_proc where proname = 'admin_handle_review_report';
--   -> postgres, service_role, authenticated فقط.
