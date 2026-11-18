-- ============================================================================
-- بلاغات التقييمات (تعليقات العملاء على المزوّدين) + قرار الإدارة
--
-- الفكرة:
--   * أي مستخدم مسجّل يفتح ملف مزوّد ويشوف تعليقات العملاء، ويقدر يبلّغ عن
--     تعليق (سبب + ملاحظة اختيارية). البلاغ يروح للإدارة بس، وصاحب التعليق
--     والمزوّد مش بيعرفوا بحاجة لحد ما تقرر.
--   * بلاغ واحد لكل مستخدم لكل تعليق (unique) — لا تكرار ولا تنسيق هجومي.
--   * القرار من لوحة الأدمن: تجاهل / حذف التعليق (إخفاؤه نهائيًا من العرض
--     والمتوسط) / تحذير صاحب التعليق أو المزوّد / حظر أي منهما بمدة.
--
-- الأمان:
--   * review_reports: RLS مفعّل + FORCE، صفر سياسات، كل الصلاحيات مسحوبة عن
--     anon/authenticated — الوصول فقط عبر الدوال أدناه.
--   * كل دوال الأدمن تبدأ بـ assert_admin() (بريد الأدمن + aal2).
--   * حذف التعليق = review_status = 'rejected' (مش DELETE) — نفس فلسفة طابور
--     التقييمات الذكي: القرار بشري ومسجّل، ومفيش فقد بيانات.
--
-- التطبيق: نُفّذ من SQL Editor في 2026-11-17 (نسخة الملف 20261117221135 — لم
-- تُسجّل صفًا في schema_migrations لأن التنفيذ لم يمر بـ apply_migration).
-- ============================================================================

begin;

-- ---------------------------------------------------------------------------
-- 1) review_reports — بلاغ واحد لكل مستخدم لكل تعليق
-- ---------------------------------------------------------------------------
create table if not exists public.review_reports (
  id          uuid primary key default gen_random_uuid(),
  rating_id   uuid not null references public.ratings(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reason      text not null check (reason in (
    'abuse',        -- سب أو إهانة
    'spam',         -- إعلان أو تكرار
    'false_info',   -- معلومات مضلّلة عن المزوّد أو الخدمة
    'contact_info', -- أرقام أو روابط تواصل خارج التطبيق
    'other'
  )),
  body        text,
  status      text not null default 'open' check (status in ('open', 'actioned', 'dismissed')),
  admin_note  text,
  decided_by  uuid references public.profiles(id),
  decided_at  timestamptz,
  created_at  timestamptz not null default now(),
  constraint review_reports_body_len
    check (body is null or char_length(btrim(body)) <= 500),
  constraint review_reports_one_per_user
    unique (rating_id, reporter_id)
);

create index if not exists review_reports_status_idx
  on public.review_reports (status, created_at desc);
create index if not exists review_reports_rating_idx
  on public.review_reports (rating_id);

alter table public.review_reports enable row level security;
alter table public.review_reports force  row level security;
revoke all on table public.review_reports from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) get_provider_reviews — نفس التعريف + rating_id (آخر عمود) عشان العميل
--    يعرف يبلّغ عن صف معيّن. ترتيب الأعمدة القديم كما هو.
--
--    ملاحظة: إضافة عمود جديد في returns table بترفضها Postgres لأنها تغيير
--    في نوع الصف المرجّع (42P13) — لازم drop ثم create. الصلاحيات تتجدّد
--    في السطرين اللي بعد التعريف فمفيش حاجة تتكسر.
-- ---------------------------------------------------------------------------
drop function if exists public.get_provider_reviews(uuid, integer, integer);

create or replace function public.get_provider_reviews(
  p_provider_id uuid,
  p_limit integer default 20,
  p_offset integer default 0
)
returns table (
  rating integer,
  comment text,
  created_at timestamptz,
  service_type_id text,
  service_name_ar text,
  service_name_en text,
  reviewer_name text,
  reviewer_avatar_id text,
  reviewer_avatar_url text,
  total_count bigint,
  rating_id uuid
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_limit integer;
  v_offset integer;
begin
  if auth.uid() is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  v_limit := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_offset := greatest(coalesce(p_offset, 0), 0);

  return query
  select
    r.rating,
    r.comment,
    r.created_at,
    o.service_type_id,
    st.name_ar,
    st.name_en,
    nullif(
      array_to_string(
        (string_to_array(trim(regexp_replace(pf.full_name, '\s+', ' ', 'g')), ' '))[1:2],
        ' '
      ),
      ''
    ) as reviewer_name,
    pf.avatar_id,
    pf.avatar_url,
    count(*) over () as total_count,
    r.id as rating_id
  from public.ratings r
  join public.orders o on o.id = r.order_id
  join public.profiles pf on pf.id = r.user_id
  left join public.service_types st on st.id = o.service_type_id
  where r.provider_id = p_provider_id
    and r.review_status = 'approved'
  order by r.created_at desc, r.id desc
  limit v_limit offset v_offset;
end;
$function$;

revoke all on function public.get_provider_reviews(uuid, integer, integer) from public, anon;
grant execute on function public.get_provider_reviews(uuid, integer, integer) to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3) submit_review_report — إبلاغ مستخدم عن تعليق منشور
--    (لا يصل لصاحب التعليق ولا للمزوّد — للإدارة فقط)
-- ---------------------------------------------------------------------------
create or replace function public.submit_review_report(
  p_rating_id uuid,
  p_reason    text,
  p_body      text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_rating   public.ratings%rowtype;
  v_reason   text := nullif(btrim(coalesce(p_reason, '')), '');
  v_body     text := nullif(btrim(coalesce(p_body, '')), '');
  v_id       uuid;
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  select * into v_rating from public.ratings where id = p_rating_id;
  -- التقييم غير المعروض يعامل كغير موجود حتى لا نكشف وجوده.
  if v_rating.id is null or v_rating.review_status <> 'approved' then
    raise exception 'REVIEW_NOT_FOUND';
  end if;

  if v_rating.user_id = v_uid then
    raise exception 'CANNOT_REPORT_OWN_REVIEW';
  end if;

  if v_reason is null
     or v_reason not in ('abuse', 'spam', 'false_info', 'contact_info', 'other') then
    raise exception 'INVALID_REPORT_REASON';
  end if;

  if v_body is not null and char_length(v_body) > 500 then
    raise exception 'REPORT_BODY_TOO_LONG';
  end if;

  insert into public.review_reports (rating_id, reporter_id, reason, body)
  values (p_rating_id, v_uid, v_reason, v_body)
  returning id into v_id;

  return v_id;
exception
  when unique_violation then
    raise exception 'REVIEW_REPORT_ALREADY_SUBMITTED';
end;
$$;

revoke all on function public.submit_review_report(uuid, text, text) from public, anon, authenticated;
grant execute on function public.submit_review_report(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4) طابور الأدمن: كل بلاغات التقييمات مع سياق التعليق والطرفين
-- ---------------------------------------------------------------------------
create or replace function public.admin_list_review_reports(
  p_status    text    default 'open',
  p_page      integer default 1,
  p_page_size integer default 25
)
returns table (
  report_id          uuid,
  status             text,
  reason             text,
  report_body        text,
  admin_note         text,
  reported_at        timestamptz,
  decided_at         timestamptz,
  rating_id          uuid,
  rating             integer,
  comment            text,
  review_status      text,
  rating_created_at  timestamptz,
  order_id           uuid,
  service_name_ar    text,
  reporter_id        uuid,
  reporter_name      text,
  reporter_phone     text,
  owner_id           uuid,
  owner_name         text,
  owner_phone        text,
  owner_warnings     bigint,
  owner_banned       boolean,
  provider_id        uuid,
  provider_name      text,
  provider_phone     text,
  provider_warnings  bigint,
  provider_banned    boolean,
  total_count        bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_status text := lower(btrim(coalesce(p_status, 'open')));
  v_page   int  := greatest(coalesce(p_page, 1), 1);
  v_size   int  := least(greatest(coalesce(p_page_size, 25), 1), 100);
begin
  perform public.assert_admin();

  if v_status not in ('open', 'actioned', 'dismissed', 'all') then
    raise exception 'REVIEW_REPORT_INVALID_STATUS';
  end if;

  return query
  select
    rr.id, rr.status, rr.reason, rr.body, rr.admin_note,
    rr.created_at, rr.decided_at,
    r.id, r.rating, r.comment, r.review_status::text, r.created_at,
    r.order_id, st.name_ar,
    rr.reporter_id, pf.full_name, pf.phone_number,
    r.user_id, op.full_name, op.phone_number,
    (select count(*) from public.account_warnings w where w.user_id = r.user_id),
    exists (select 1 from auth.users u
             where u.id = r.user_id
               and u.banned_until is not null
               and u.banned_until > now()),
    r.provider_id,
    coalesce(nullif(btrim(pw.workshop_name), ''), pp.full_name),
    pp.phone_number,
    (select count(*) from public.account_warnings w where w.user_id = r.provider_id),
    exists (select 1 from auth.users u
             where u.id = r.provider_id
               and u.banned_until is not null
               and u.banned_until > now()),
    count(*) over ()
  from public.review_reports rr
  join public.ratings r  on r.id = rr.rating_id
  join public.profiles pf on pf.id = rr.reporter_id
  join public.profiles op on op.id = r.user_id
  join public.profiles pp on pp.id = r.provider_id
  left join public.providers pw on pw.id = r.provider_id
  left join public.orders o on o.id = r.order_id
  left join public.service_types st on st.id = o.service_type_id
  where (v_status = 'all' or rr.status = v_status)
  order by
    case when rr.status = 'open' then 0 else 1 end,
    rr.created_at desc,
    rr.id desc
  limit v_size offset (v_page - 1) * v_size;
end;
$function$;

revoke all on function public.admin_list_review_reports(text, integer, integer)
  from public, anon, authenticated;
grant execute on function public.admin_list_review_reports(text, integer, integer)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 5) قرار الأدمن على بلاغ تعليق — إجراء واحد لكل بلاغ:
--    dismiss          تجاهل البلاغ (مفيش أثر على حد)
--    hide_review      حذف التعليق من العرض والمتوسط (review_status='rejected')
--    warn_commenter   تحذير صاحب التعليق
--    warn_provider    تحذير المزوّد
--    ban_commenter    حظر صاحب التعليق (p_block_days إلزامي)
--    ban_provider     حظر المزوّد (p_block_days إلزامي)
-- ---------------------------------------------------------------------------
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
                      'ban_commenter', 'ban_provider') then
    raise exception 'INVALID_REPORT_ACTION';
  end if;
  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;
  if v_action in ('ban_commenter', 'ban_provider') then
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

  -- ── حظر أحد الطرفين ──
  elsif v_action in ('ban_commenter', 'ban_provider') then
    v_target := case
                  when v_action = 'ban_commenter' then v_rating.user_id
                  else v_rating.provider_id
                end;

    v_blocked := public.admin_ban_user(
      v_target,
      coalesce(v_note, 'مخالفة معايير الاستخدام في تعليق على ملف مزوّد'),
      p_block_days
    );
  end if;

  -- ── قفل البلاغ ورد على المبلّغ ──
  update public.review_reports
     set status     = case when v_action = 'dismiss' then 'dismissed' else 'actioned' end,
         admin_note = v_note,
         decided_by = auth.uid(),
         decided_at = now()
   where id = v_report.id;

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

revoke all on function public.admin_handle_review_report(uuid, text, text, integer)
  from public, anon, authenticated;
grant execute on function public.admin_handle_review_report(uuid, text, text, integer)
  to authenticated;

commit;

-- ============================================================================
-- التحقق بعد التطبيق:
--   select relname, relrowsecurity, relforcerowsecurity from pg_class
--    where relname = 'review_reports';                    -- true, true
--   select count(*) from pg_policies where tablename = 'review_reports'; -- 0
--   select grantee, privilege_type from information_schema.routine_privileges
--    where routine_name like '%review_report%' and grantee in ('anon','authenticated');
--    -> anon غائب تمامًا، authenticated فقط على submit/admin_* .
-- ============================================================================
