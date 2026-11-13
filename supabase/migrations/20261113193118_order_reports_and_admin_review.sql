-- ============================================================================
--  الشكاوى المرتبطة بالطلب + تحذيرات الحساب + مراجعة الإدارة
--  Applied to the live project as 20261113193118.
--  Actor FKs (decided_by / issued_by) were corrected in 20261113193255.
--
--  Threat model / why it is shaped this way:
--   * The accused user is never told about a report until an admin CONFIRMS it.
--     Nothing in this file lets a reporter push text at the counterparty — the
--     report row is visible to admins only (RLS forced, zero policies, all
--     grants revoked from anon/authenticated, reachable only via SECURITY
--     DEFINER functions below).
--   * A reporter can only report an order they actually took part in, and only
--     one report per party per order — no brigading, no duplicate spam.
--   * Confirming a report creates a warning row + a notification to the accused
--     and an admin_audit_log entry. Dismissing leaves no trace on the accused.
--   * Blocking reuses the existing hardened admin_ban_user (auth.users
--     .banned_until + session revocation + audit), never a second mechanism.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1) order_reports — بلاغ واحد لكل طرف في الطلب
-- ---------------------------------------------------------------------------
create table if not exists public.order_reports (
  id            uuid primary key default gen_random_uuid(),
  order_id      uuid not null references public.orders(id) on delete cascade,
  reporter_id   uuid not null references public.profiles(id) on delete cascade,
  reporter_role text not null check (reporter_role in ('owner', 'provider')),
  accused_id    uuid not null references public.profiles(id) on delete cascade,
  accused_role  text not null check (accused_role in ('owner', 'provider')),
  category      text not null check (category in (
    'no_show',          -- المزوّد لم يحضر / العميل لم يرد في الميعاد
    'price_mismatch',   -- السعر النهائي مختلف عن المتفق عليه
    'wrong_service',    -- خدمة مختلفة عن المطلوب
    'rude',             -- تعامل غير لائق
    'safety',           -- خطر على السلامة
    'fraud',            -- نصب أو محاولة احتيال
    'other'
  )),
  body          text not null,
  status        text not null default 'open' check (status in ('open', 'confirmed', 'dismissed')),
  admin_note    text,
  decided_by    uuid references public.profiles(id),
  decided_at    timestamptz,
  warning_id    uuid,
  created_at    timestamptz not null default now(),
  constraint order_reports_body_len check (char_length(btrim(body)) between 10 and 1500),
  constraint order_reports_one_per_party unique (order_id, reporter_id)
);

create index if not exists order_reports_status_idx  on public.order_reports (status, created_at desc);
create index if not exists order_reports_accused_idx on public.order_reports (accused_id, created_at desc);
create index if not exists order_reports_order_idx   on public.order_reports (order_id);

alter table public.order_reports enable row level security;
alter table public.order_reports force  row level security;
revoke all on table public.order_reports from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2) account_warnings — تحذير موثّق على الحساب (يقرأه صاحبه فقط)
-- ---------------------------------------------------------------------------
create table if not exists public.account_warnings (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles(id) on delete cascade,
  report_id     uuid references public.order_reports(id) on delete set null,
  kind          text not null default 'warning' check (kind in ('warning')),
  category      text not null,
  message       text,
  issued_by     uuid references public.profiles(id),
  created_at    timestamptz not null default now()
);

create index if not exists account_warnings_user_idx on public.account_warnings (user_id, created_at desc);

alter table public.account_warnings enable row level security;
alter table public.account_warnings force  row level security;
revoke all on table public.account_warnings from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3) submit_order_report — العميل أو المزوّد يبلّغ عن مشكلة في طلب حقيقي
-- ---------------------------------------------------------------------------
create or replace function public.submit_order_report(
  p_order_id uuid,
  p_category text,
  p_body     text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_order    public.orders%rowtype;
  v_role     text;
  v_accused  uuid;
  v_acc_role text;
  v_category text := nullif(btrim(coalesce(p_category, '')), '');
  v_body     text := nullif(btrim(coalesce(p_body, '')), '');
  v_id       uuid;
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if not found then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  if v_order.car_owner_id = v_uid then
    v_role     := 'owner';
    v_accused  := v_order.provider_id;
    v_acc_role := 'provider';
  elsif v_order.provider_id = v_uid then
    v_role     := 'provider';
    v_accused  := v_order.car_owner_id;
    v_acc_role := 'owner';
  else
    raise exception 'NOT_REPORT_PARTICIPANT';
  end if;

  if v_accused is null then
    raise exception 'NO_COUNTERPARTY';
  end if;

  if v_order.status not in ('priced', 'confirmed', 'completed', 'cancelled',
                            'rejected_by_provider', 'rejected_by_owner') then
    raise exception 'ORDER_NOT_REPORTABLE';
  end if;

  if v_category is null or v_category not in ('no_show', 'price_mismatch', 'wrong_service',
                                              'rude', 'safety', 'fraud', 'other') then
    raise exception 'INVALID_REPORT_CATEGORY';
  end if;

  if v_body is null or char_length(v_body) < 10 then
    raise exception 'REPORT_BODY_TOO_SHORT';
  end if;
  if char_length(v_body) > 1500 then
    raise exception 'REPORT_BODY_TOO_LONG';
  end if;

  insert into public.order_reports (order_id, reporter_id, reporter_role, accused_id, accused_role, category, body)
  values (p_order_id, v_uid, v_role, v_accused, v_acc_role, v_category, v_body)
  returning id into v_id;

  return v_id;
exception
  when unique_violation then
    raise exception 'REPORT_ALREADY_SUBMITTED';
end;
$$;

revoke all on function public.submit_order_report(uuid, text, text) from public, anon, authenticated;
grant execute on function public.submit_order_report(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4) بلاغاتي وتحذيراتي — للمستخدم نفسه فقط
-- ---------------------------------------------------------------------------
create or replace function public.get_my_order_reports(p_limit integer default 30)
returns table (
  id           uuid,
  order_id     uuid,
  status       text,
  category     text,
  body         text,
  admin_note   text,
  service_name text,
  created_at   timestamptz,
  decided_at   timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_lim int  := least(greatest(coalesce(p_limit, 30), 1), 100);
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  return query
  select r.id, r.order_id, r.status, r.category, r.body, r.admin_note,
         st.name_ar, r.created_at, r.decided_at
  from public.order_reports r
  left join public.service_types st on st.id = (
    select o.service_type_id from public.orders o where o.id = r.order_id
  )
  where r.reporter_id = v_uid
  order by r.created_at desc
  limit v_lim;
end;
$$;

revoke all on function public.get_my_order_reports(integer) from public, anon, authenticated;
grant execute on function public.get_my_order_reports(integer) to authenticated;

create or replace function public.get_my_warnings(p_limit integer default 20)
returns table (
  id         uuid,
  category   text,
  message    text,
  report_id  uuid,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_lim int  := least(greatest(coalesce(p_limit, 20), 1), 100);
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  return query
  select w.id, w.category, w.message, w.report_id, w.created_at
  from public.account_warnings w
  where w.user_id = v_uid
  order by w.created_at desc
  limit v_lim;
end;
$$;

revoke all on function public.get_my_warnings(integer) from public, anon, authenticated;
grant execute on function public.get_my_warnings(integer) to authenticated;

-- ---------------------------------------------------------------------------
-- 5) ملف المخاطر — «علم بنشاط الشخص قبل ما الشكوى توصل له»
--    يُستخدم في كشف الشكوى وفي كشف المستخدم باللوحة.
-- ---------------------------------------------------------------------------
create or replace function public.admin_user_risk_profile(p_user_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_role text;
begin
  perform public.assert_admin();

  select pr.role::text into v_role from public.profiles pr where pr.id = p_user_id;
  if not found then
    raise exception 'USER_NOT_FOUND';
  end if;

  return jsonb_build_object(
    'user_id', p_user_id,
    'role', v_role,
    'joined_at',           (select created_at from public.profiles where id = p_user_id),
    'last_sign_in_at',     (select last_sign_in_at from auth.users where id = p_user_id),
    'orders_as_owner',     (select count(*) from public.orders where car_owner_id = p_user_id),
    'orders_as_provider',  (select count(*) from public.orders where provider_id = p_user_id),
    'orders_completed',    (select count(*) from public.orders
                             where (car_owner_id = p_user_id or provider_id = p_user_id)
                               and status = 'completed'),
    'orders_cancelled',    (select count(*) from public.orders
                             where (car_owner_id = p_user_id or provider_id = p_user_id)
                               and status = 'cancelled'),
    'owner_cancellations', (select count(*) from public.orders
                             where car_owner_id = p_user_id and status = 'cancelled'),
    'rejected_by_owner',   (select count(*) from public.orders
                             where provider_id = p_user_id and status = 'rejected_by_owner'),
    'reports_filed',       (select count(*) from public.order_reports where reporter_id = p_user_id),
    'reports_against',     (select count(*) from public.order_reports where accused_id = p_user_id),
    'reports_confirmed',   (select count(*) from public.order_reports
                             where accused_id = p_user_id and status = 'confirmed'),
    'warnings_count',      (select count(*) from public.account_warnings where user_id = p_user_id),
    'last_warning_at',     (select max(created_at) from public.account_warnings where user_id = p_user_id),
    'ratings_avg',         (select round(avg(rating)::numeric, 2) from public.ratings
                             where provider_id = p_user_id and counted_in_average),
    'ratings_count',       (select count(*) from public.ratings
                             where provider_id = p_user_id and counted_in_average),
    'banned_until',        (select banned_until from auth.users where id = p_user_id),
    'is_banned',           exists (
                             select 1 from auth.users u
                             where u.id = p_user_id
                               and u.banned_until is not null
                               and u.banned_until > now())
  );
end;
$$;

revoke all on function public.admin_user_risk_profile(uuid) from public, anon, authenticated;
grant execute on function public.admin_user_risk_profile(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6) قائمة الشكاوى للإدارة
-- ---------------------------------------------------------------------------
create or replace function public.admin_list_reports(
  p_status    text    default null,
  p_search    text    default null,
  p_page      integer default 1,
  p_page_size integer default 25
)
returns table (
  id                      uuid,
  status                  text,
  category                text,
  body                    text,
  order_id                uuid,
  order_status            text,
  service_name            text,
  reporter_id             uuid,
  reporter_name           text,
  reporter_role           text,
  accused_id              uuid,
  accused_name            text,
  accused_role            text,
  accused_banned          boolean,
  accused_confirmed_count bigint,
  order_created_at        timestamptz,
  created_at              timestamptz,
  decided_at              timestamptz,
  total_count             bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page   int  := greatest(coalesce(p_page, 1), 1);
  v_size   int  := least(greatest(coalesce(p_page_size, 25), 1), 100);
  v_status text := nullif(btrim(coalesce(p_status, '')), '');
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
begin
  perform public.assert_admin();

  if v_status is not null and v_status not in ('open', 'confirmed', 'dismissed') then
    raise exception 'REPORT_INVALID_STATUS';
  end if;

  return query
  select r.id, r.status, r.category, r.body,
         r.order_id, o.status::text, st.name_ar,
         r.reporter_id, rp.full_name, r.reporter_role,
         r.accused_id, ap.full_name, r.accused_role,
         exists (
           select 1 from auth.users u
           where u.id = r.accused_id
             and u.banned_until is not null
             and u.banned_until > now()) as accused_banned,
         (select count(*) from public.order_reports x
           where x.accused_id = r.accused_id and x.status = 'confirmed') as accused_confirmed_count,
         o.created_at, r.created_at, r.decided_at,
         count(*) over () as total_count
  from public.order_reports r
  join public.orders o    on o.id = r.order_id
  left join public.service_types st on st.id = o.service_type_id
  left join public.profiles rp on rp.id = r.reporter_id
  left join public.profiles ap on ap.id = r.accused_id
  where (v_status is null or r.status = v_status)
    and (v_search is null
         or rp.full_name ilike '%' || v_search || '%'
         or ap.full_name ilike '%' || v_search || '%'
         or r.body      ilike '%' || v_search || '%')
  order by
    case when r.status = 'open' then 0 else 1 end,
    r.created_at desc,
    r.id desc
  limit v_size offset (v_page - 1) * v_size;
end;
$$;

revoke all on function public.admin_list_reports(text, text, integer, integer) from public, anon, authenticated;
grant execute on function public.admin_list_reports(text, text, integer, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- 7) كشف شكوى واحدة بكل ما يحتاجه الأدمن قبل القرار
-- ---------------------------------------------------------------------------
create or replace function public.admin_get_report(p_report_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_report public.order_reports%rowtype;
  v_order  public.orders%rowtype;
begin
  perform public.assert_admin();

  select * into v_report from public.order_reports where id = p_report_id;
  if not found then
    raise exception 'REPORT_NOT_FOUND';
  end if;

  select * into v_order from public.orders where id = v_report.order_id;

  return jsonb_build_object(
    'report', jsonb_build_object(
      'id',            v_report.id,
      'order_id',      v_report.order_id,
      'status',        v_report.status,
      'category',      v_report.category,
      'body',          v_report.body,
      'reporter_id',   v_report.reporter_id,
      'reporter_role', v_report.reporter_role,
      'accused_id',    v_report.accused_id,
      'accused_role',  v_report.accused_role,
      'admin_note',    v_report.admin_note,
      'decided_at',    v_report.decided_at,
      'warning_id',    v_report.warning_id,
      'created_at',    v_report.created_at
    ),
    'order', jsonb_build_object(
      'id',         v_order.id,
      'status',     v_order.status::text,
      'service',    (select name_ar from public.service_types where id = v_order.service_type_id),
      'price',      v_order.offered_price,
      'currency',   v_order.currency,
      'notes',      v_order.notes,
      'provider_notes', v_order.provider_notes,
      'attachments',v_order.attachments,
      'provider_attachments', v_order.provider_attachments,
      'eta_minutes',v_order.eta_minutes,
      'address',    v_order.address_text,
      'created_at', v_order.created_at,
      'updated_at', v_order.updated_at
    ),
    'reporter', public.admin_user_risk_profile(v_report.reporter_id),
    'accused',  public.admin_user_risk_profile(v_report.accused_id),
    'events', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'event',      e.event,
        'actor_id',   e.actor_id,
        'created_at', e.created_at
      ) order by e.created_at), '[]'::jsonb)
      from (
        select * from public.order_events
        where order_id = v_report.order_id
        order by created_at desc
        limit 20
      ) e
    ),
    'warnings', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id',         w.id,
        'category',   w.category,
        'message',    w.message,
        'report_id',  w.report_id,
        'created_at', w.created_at
      ) order by w.created_at desc), '[]'::jsonb)
      from (
        select * from public.account_warnings
        where user_id = v_report.accused_id
        order by created_at desc
        limit 10
      ) w
    )
  );
end;
$$;

revoke all on function public.admin_get_report(uuid) from public, anon, authenticated;
grant execute on function public.admin_get_report(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 8) قرار الأدمن: تأكيد (تحذير + إشعار) أو تجاهل — والحظر اختياري
-- ---------------------------------------------------------------------------
create or replace function public.admin_decide_report(
  p_report_id  uuid,
  p_decision   text,
  p_note       text    default null,
  p_block_days integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_report  public.order_reports%rowtype;
  v_decision text := nullif(btrim(coalesce(p_decision, '')), '');
  v_note     text := nullif(btrim(coalesce(p_note, '')), '');
  v_warning  uuid;
  v_blocked  timestamptz;
  v_banned   boolean;
  v_title    text;
  v_body     text;
begin
  perform public.assert_admin();

  if v_decision is null or v_decision not in ('confirmed', 'dismissed') then
    raise exception 'INVALID_DECISION';
  end if;
  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;
  if p_block_days is not null and p_block_days not in (1, 3, 7, 14, 30) then
    raise exception 'INVALID_DURATION';
  end if;
  if p_block_days is not null and v_decision <> 'confirmed' then
    raise exception 'BLOCK_REQUIRES_CONFIRMATION';
  end if;

  select * into v_report from public.order_reports where id = p_report_id for update;
  if not found then
    raise exception 'REPORT_NOT_FOUND';
  end if;
  if v_report.status <> 'open' then
    raise exception 'REPORT_ALREADY_DECIDED';
  end if;

  if v_decision = 'confirmed' then
    insert into public.account_warnings (user_id, report_id, category, message, issued_by)
    values (v_report.accused_id, v_report.id, v_report.category, v_note, auth.uid())
    returning id into v_warning;

    v_title := 'تحذير من إدارة محور';
    v_body  := coalesce(
      v_note,
      'تلقّيت تحذيرًا بسبب مخالفة معايير الاستخدام في أحد طلباتك. راجع معايير الاستخدام والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'
    );

    insert into public.notifications (user_id, type, metadata)
    values (
      v_report.accused_id,
      'account_warning',
      jsonb_build_object(
        'title',     v_title,
        'body',      v_body,
        'note',      v_note,
        'category',  v_report.category,
        'order_id',  v_report.order_id,
        'report_id', v_report.id
      )
    );

    if p_block_days is not null then
      select exists (
        select 1 from auth.users u
        where u.id = v_report.accused_id
          and u.banned_until is not null
          and u.banned_until > now()
      ) into v_banned;

      if not v_banned then
        v_blocked := public.admin_ban_user(
          v_report.accused_id,
          coalesce(v_note, 'مخالفة معايير الاستخدام بعد تأكيد شكوى'),
          p_block_days
        );
      end if;
    end if;
  else
    insert into public.notifications (user_id, type, metadata)
    values (
      v_report.reporter_id,
      'report_reviewed',
      jsonb_build_object(
        'decision',  'dismissed',
        'order_id',  v_report.order_id,
        'report_id', v_report.id
      )
    );
  end if;

  update public.order_reports
  set status      = v_decision,
      admin_note  = v_note,
      decided_by  = auth.uid(),
      decided_at  = now(),
      warning_id  = v_warning
  where id = v_report.id;

  if v_decision = 'confirmed' then
    insert into public.notifications (user_id, type, metadata)
    values (
      v_report.reporter_id,
      'report_reviewed',
      jsonb_build_object(
        'decision',  'confirmed',
        'order_id',  v_report.order_id,
        'report_id', v_report.id
      )
    );
  end if;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    auth.uid(),
    'decide_report',
    v_report.accused_id,
    jsonb_build_object(
      'report_id',      v_report.id,
      'order_id',       v_report.order_id,
      'decision',       v_decision,
      'category',       v_report.category,
      'note',           v_note,
      'warning_id',     v_warning,
      'block_days',     p_block_days,
      'blocked_until',  v_blocked
    )
  );

  return jsonb_build_object(
    'report_id',     v_report.id,
    'status',        v_decision,
    'warning_id',    v_warning,
    'blocked_until', v_blocked,
    'already_banned', coalesce(v_banned, false)
  );
end;
$$;

revoke all on function public.admin_decide_report(uuid, text, text, integer) from public, anon, authenticated;
grant execute on function public.admin_decide_report(uuid, text, text, integer) to authenticated;

-- ---------------------------------------------------------------------------
-- 9) تحذير مستقل (بدون شكوى) — للمخالفات اللي الأدمن شافها بنفسه
-- ---------------------------------------------------------------------------
create or replace function public.admin_warn_user(
  p_user_id  uuid,
  p_category text,
  p_note     text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_category text := nullif(btrim(coalesce(p_category, '')), '');
  v_note     text := nullif(btrim(coalesce(p_note, '')), '');
  v_warning  uuid;
  v_body     text;
begin
  perform public.assert_admin();

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'USER_NOT_FOUND';
  end if;
  if v_category is null or v_category not in ('no_show', 'price_mismatch', 'wrong_service',
                                              'rude', 'safety', 'fraud', 'other') then
    raise exception 'INVALID_REPORT_CATEGORY';
  end if;
  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;

  insert into public.account_warnings (user_id, report_id, category, message, issued_by)
  values (p_user_id, null, v_category, v_note, v_uid)
  returning id into v_warning;

  v_body := coalesce(
    v_note,
    'تلقّيت تحذيرًا بسبب مخالفة معايير الاستخدام. راجع معايير الاستخدام والتزم بها؛ التكرار قد يؤدي إلى حظر الحساب.'
  );

  insert into public.notifications (user_id, type, metadata)
  values (
    p_user_id,
    'account_warning',
    jsonb_build_object(
      'title',    'تحذير من إدارة محور',
      'body',     v_body,
      'note',     v_note,
      'category', v_category
    )
  );

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    v_uid,
    'warn_user',
    p_user_id,
    jsonb_build_object('warning_id', v_warning, 'category', v_category, 'note', v_note)
  );

  return v_warning;
end;
$$;

revoke all on function public.admin_warn_user(uuid, text, text) from public, anon, authenticated;
grant execute on function public.admin_warn_user(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 10) تحذيرات أي مستخدم للأدمن (تبويب في كشف المستخدم)
-- ---------------------------------------------------------------------------
create or replace function public.admin_list_user_warnings(p_user_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform public.assert_admin();

  return (
    select coalesce(jsonb_agg(jsonb_build_object(
      'id',         w.id,
      'category',   w.category,
      'message',    w.message,
      'report_id',  w.report_id,
      'order_id',   r.order_id,
      'issued_by',  w.issued_by,
      'created_at', w.created_at
    ) order by w.created_at desc), '[]'::jsonb)
    from (
      select * from public.account_warnings
      where user_id = p_user_id
      order by created_at desc
      limit 50
    ) w
    left join public.order_reports r on r.id = w.report_id
  );
end;
$$;

revoke all on function public.admin_list_user_warnings(uuid) from public, anon, authenticated;
grant execute on function public.admin_list_user_warnings(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Verification (run after applying):
--   select grantee, privilege_type from information_schema.routine_privileges
--    where routine_name in ('submit_order_report','admin_decide_report')
--      and grantee in ('anon','authenticated');
--   -> anon must be absent everywhere; authenticated only where intended.
--   select toast? no. Expected: order_reports/account_warnings have
--   relrowsecurity = relforcerowsecurity = true and zero policies.
-- ---------------------------------------------------------------------------
