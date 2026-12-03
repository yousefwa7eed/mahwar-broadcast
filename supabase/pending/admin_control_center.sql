-- =============================================================================
-- admin_control_center.sql — مركز التحكم: القدرات الإدارية الناقصة + سجل أحداث
-- التطبيق + تحليلات أعمق. لم تُطبَّق بعد.
--
-- طريقة التنفيذ (مرة واحدة):
--   SQL Editor → الصق الملف كاملًا → Run. الملف كله داخل transaction واحد:
--   إما يُطبَّق كله أو لا شيء. آمن التكرار (create or replace / if not exists).
--   بعد النجاح: انقله إلى supabase/migrations/<النسخة الحقيقية>_admin_control_center.sql
--   وسجّله في migrations_live.json (tools/check_migrations.mjs --update-baseline).
--
-- ما يضيفه:
--   1) client_events: قناة أحداث التطبيق (شاشة/طلب/جلسة/خطأ) + قراءة أدمن + تقليم.
--   2) طرد فوري، تغيير دور، ملاحظات داخلية، بحث سريع، خط زمني لمستخدم.
--   3) تحليلات: قمع داخل نافذة زمنية، أفواج احتفاظ، دورة حياة، قمع الشاشات،
--      تجميع الأخطاء، سجل التدقيق، صحة النظام، الطلبات الحية.
--
-- نموذج التهديد / لماذا هكذا:
--   * كل الدوال SECURITY DEFINER + set search_path = '' + assert_admin()
--     (الذي يشترط aal2)، وتُسحب من public/anon وتُمنح لـ authenticated فقط.
--   * client_events: RLS + FORCE بلا أي policy، والكتابة عبر دالة واحدة
--     تتحقق من كل حقل، تخبط النصوص بطول، وتفرض ميزانية 600 صف/ساعة لكل
--     مستخدم مع صمت تام عند التجاوز. لا معلومة شخصية في الحقول.
--   * admin_user_notes: نفس نمط جداول الأدمن (RLS FORCE، صفر policies،
--     لا صلاحيات مباشرة). القراءة/الكتابة عبر دوال assert_admin فقط.
--   * الطرد الفوري يحذف جلسات GoTrue للمستخدم فقط ولا يمس أحدًا غيره،
--     ويُسجَّل في admin_audit_log مع السبب.
--   * كل إجراء مؤثر (دور/طرد/ملاحظة) يكتب صفًا في admin_audit_log.
-- =============================================================================

begin;

-- 0) سجل أحداث التطبيق ----------------------------------------------------------
create table if not exists public.client_events (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid references public.profiles(id) on delete cascade,
  kind         text not null check (kind in ('page', 'request', 'auth', 'error')),
  name         text not null check (char_length(name) between 1 and 120),
  severity     text not null default 'warn' check (severity in ('info', 'warn', 'error')),
  occurrences  integer not null default 1 check (occurrences between 1 and 1000),
  duration_ms  integer check (duration_ms between 0 and 600000),
  http_status  smallint check (http_status between 100 and 599),
  detail       jsonb not null default '{}'::jsonb
                 check (pg_column_size(detail) <= 2048),
  app_version  text check (char_length(app_version) <= 24),
  platform     text check (platform in ('android', 'ios', 'web', 'other')),
  mode         text check (mode in ('debug', 'profile', 'release')),
  created_at   timestamptz not null default now()
);

create index if not exists client_events_created_idx
  on public.client_events (created_at desc);
create index if not exists client_events_user_time_idx
  on public.client_events (user_id, created_at desc);
create index if not exists client_events_name_time_idx
  on public.client_events (name, created_at desc);
create index if not exists client_events_kind_time_idx
  on public.client_events (kind, created_at desc);

alter table public.client_events enable row level security;
alter table public.client_events force row level security;
revoke all on table public.client_events from public, anon, authenticated;

-- 0.1) كتابة العميل: دفعة أحداث (كل عنصر يحمل occurrences بعد التجميع) ----------
create or replace function public.log_client_events(
  p_events      jsonb,
  p_app_version text default null,
  p_platform    text default null,
  p_mode        text default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid      uuid := auth.uid();
  v_budget   integer;
  v_inserted integer := 0;
  v_platform text;
  v_mode     text;
begin
  -- قبل الدخول لا هوية تُربط بها الأحداث: صمت بدل استهلاك حصة anon.
  if v_uid is null then
    return 0;
  end if;
  if p_events is null or jsonb_typeof(p_events) <> 'array' then
    return 0;
  end if;

  select coalesce(sum(occurrences), 0)
    into v_budget
  from public.client_events
  where user_id = v_uid
    and created_at > now() - interval '1 hour';

  if v_budget >= 600 then
    return 0;
  end if;

  v_platform := case p_platform
                  when 'android' then 'android'
                  when 'ios' then 'ios'
                  when 'web' then 'web'
                  else 'other'
                end;
  v_mode := case p_mode
              when 'debug' then 'debug'
              when 'profile' then 'profile'
              when 'release' then 'release'
              else null
            end;

  insert into public.client_events
    (user_id, kind, name, severity, occurrences, duration_ms, http_status,
     detail, app_version, platform, mode)
  select
    v_uid,
    t.elem ->> 'kind',
    btrim(t.elem ->> 'name'),
    case t.elem ->> 'severity'
      when 'error' then 'error'
      when 'warn' then 'warn'
      else 'info'
    end,
    least(greatest(
      case when (t.elem ->> 'occurrences') ~ '^[0-9]{1,4}$'
           then (t.elem ->> 'occurrences')::int else 1 end, 1), 1000),
    case when (t.elem ->> 'duration_ms') ~ '^[0-9]{1,6}$'
         then (t.elem ->> 'duration_ms')::int end,
    case when (t.elem ->> 'http_status') ~ '^[0-9]{3}$'
         then (t.elem ->> 'http_status')::smallint end,
    case
      when jsonb_typeof(t.elem -> 'detail') = 'object'
       and pg_column_size(t.elem -> 'detail') <= 2048
      then t.elem -> 'detail'
      else '{}'::jsonb
    end,
    left(nullif(btrim(coalesce(p_app_version, '')), ''), 24),
    v_platform,
    v_mode
  from jsonb_array_elements(p_events) with ordinality as t(elem, ord)
  where t.ord <= 30
    and jsonb_typeof(t.elem) = 'object'
    and t.elem ->> 'kind' in ('page', 'request', 'auth', 'error')
    and char_length(btrim(coalesce(t.elem ->> 'name', ''))) between 1 and 120;

  get diagnostics v_inserted = row_count;
  return v_inserted;
end;
$function$;

revoke all on function public.log_client_events(jsonb, text, text, text) from public, anon;
grant execute on function public.log_client_events(jsonb, text, text, text) to authenticated;

-- 0.2) قراءة الأدمن: أحداث مصفّاة -------------------------------------------------
create or replace function public.admin_client_events(
  p_days      int default 7,
  p_kind      text default null,
  p_severity  text default null,
  p_search    text default null,
  p_page      int default 1,
  p_page_size int default 30
)
returns table (
  id           uuid,
  created_at   timestamptz,
  user_id      uuid,
  user_name    text,
  user_phone   text,
  user_role    text,
  kind         text,
  name         text,
  severity     text,
  occurrences  integer,
  duration_ms  integer,
  http_status  smallint,
  detail       jsonb,
  app_version  text,
  platform     text,
  mode         text,
  total_count  bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_days     int  := least(greatest(coalesce(p_days, 7), 1), 90);
  v_page     int  := greatest(coalesce(p_page, 1), 1);
  v_size     int  := least(greatest(coalesce(p_page_size, 30), 1), 100);
  v_kind     text := nullif(btrim(coalesce(p_kind, '')), '');
  v_severity text := nullif(btrim(coalesce(p_severity, '')), '');
  v_search   text := nullif(btrim(coalesce(p_search, '')), '');
begin
  perform public.assert_admin();

  if v_kind is not null and v_kind not in ('page', 'request', 'auth', 'error') then
    raise exception 'CLIENT_EVENTS_INVALID_KIND';
  end if;
  if v_severity is not null and v_severity not in ('info', 'warn', 'error') then
    raise exception 'CLIENT_EVENTS_INVALID_SEVERITY';
  end if;

  return query
  select e.id, e.created_at, e.user_id,
         p.full_name, p.phone_number, p.role::text,
         e.kind, e.name, e.severity, e.occurrences, e.duration_ms,
         e.http_status, e.detail, e.app_version, e.platform, e.mode,
         count(*) over () as total_count
  from public.client_events e
  left join public.profiles p on p.id = e.user_id
  where e.created_at > now() - make_interval(days => v_days)
    and (v_kind is null or e.kind = v_kind)
    and (v_severity is null or e.severity = v_severity)
    and (v_search is null
         or e.name ilike '%' || v_search || '%'
         or p.full_name ilike '%' || v_search || '%'
         or p.phone_number ilike '%' || v_search || '%')
  order by e.created_at desc, e.id desc
  limit v_size offset (v_page - 1) * v_size;
end;
$function$;

revoke all on function public.admin_client_events(int, text, text, text, int, int) from public, anon;
grant execute on function public.admin_client_events(int, text, text, text, int, int)
  to authenticated, service_role;

-- 0.3) ملخص الأحداث: أرقام + أعلى التوقيعات ------------------------------------
create or replace function public.admin_client_events_overview(
  p_days int default 7
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_days  int := least(greatest(coalesce(p_days, 7), 1), 90);
  v_since timestamptz := now() - make_interval(days => least(greatest(coalesce(p_days, 7), 1), 90));
  v_stats jsonb;
  v_top   jsonb;
begin
  perform public.assert_admin();

  select jsonb_build_object(
           'events',      coalesce(sum(e.occurrences), 0),
           'errors',      coalesce(sum(e.occurrences) filter (where e.severity = 'error'), 0),
           'warns',       coalesce(sum(e.occurrences) filter (where e.severity = 'warn'), 0),
           'users',       count(distinct e.user_id),
           'auth_events', coalesce(sum(e.occurrences) filter (where e.kind = 'auth'), 0),
           'slow',        coalesce(sum(e.occurrences) filter (where e.duration_ms is not null), 0)
         )
    into v_stats
  from public.client_events e
  where e.created_at > v_since;

  select coalesce(
           jsonb_agg(
             jsonb_build_object(
               'kind', g.kind,
               'name', g.name,
               'severity', g.severity,
               'events', g.events,
               'users', g.users,
               'last_seen', g.last_seen
             )
             order by g.events desc
           ),
           '[]'::jsonb
         )
    into v_top
  from (
    select e.kind, e.name,
           case
             when bool_or(e.severity = 'error') then 'error'
             when bool_or(e.severity = 'warn') then 'warn'
             else 'info'
           end as severity,
           sum(e.occurrences) as events,
           count(distinct e.user_id) as users,
           max(e.created_at) as last_seen
    from public.client_events e
    where e.created_at > v_since
    group by e.kind, e.name
    order by sum(e.occurrences) desc
    limit 12
  ) g;

  return jsonb_build_object('days', v_days, 'stats', v_stats, 'top', v_top);
end;
$function$;

revoke all on function public.admin_client_events_overview(int) from public, anon;
grant execute on function public.admin_client_events_overview(int)
  to authenticated, service_role;

-- 0.4) احتفاظ 30 يومًا ----------------------------------------------------------
create or replace function public.cleanup_client_events()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_count integer := 0;
begin
  delete from public.client_events
  where created_at <= now() - interval '30 days';
  get diagnostics v_count = row_count;
  return v_count;
end;
$function$;

revoke execute on function public.cleanup_client_events() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'cleanup-client-events') then
    perform cron.unschedule('cleanup-client-events');
  end if;
  perform cron.schedule(
    'cleanup-client-events',
    '25 2 * * *',
    'select public.cleanup_client_events();'
  );
end;
$$;

-- 1) ملاحظات داخلية عن المستخدمين -----------------------------------------------
create table if not exists public.admin_user_notes (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null references public.profiles(id) on delete cascade,
  admin_id   uuid not null references auth.users (id) on delete cascade,
  note       text not null check (char_length(btrim(note)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists admin_user_notes_user_idx
  on public.admin_user_notes (user_id, created_at desc);

alter table public.admin_user_notes enable row level security;
alter table public.admin_user_notes force row level security;
revoke all on table public.admin_user_notes from public, anon, authenticated;

create or replace function public.admin_add_user_note(
  p_user_id uuid,
  p_note    text
)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_id   uuid;
begin
  perform public.assert_admin();

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'USER_NOT_FOUND';
  end if;
  if v_note is null or char_length(v_note) < 2 then
    raise exception 'NOTE_REQUIRED';
  end if;
  if char_length(v_note) > 2000 then
    raise exception 'NOTE_TOO_LONG';
  end if;

  insert into public.admin_user_notes (user_id, admin_id, note)
  values (p_user_id, auth.uid(), v_note)
  returning id into v_id;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (auth.uid(), 'user_note', p_user_id, jsonb_build_object('note_id', v_id));

  return v_id;
end;
$function$;

revoke all on function public.admin_add_user_note(uuid, text) from public, anon, authenticated;
grant execute on function public.admin_add_user_note(uuid, text) to authenticated;

create or replace function public.admin_list_user_notes(p_user_id uuid)
returns table (
  id         uuid,
  note       text,
  admin_id   uuid,
  admin_name text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  perform public.assert_admin();

  return query
  select n.id, n.note, n.admin_id, pr.full_name, n.created_at
  from public.admin_user_notes n
  left join public.profiles pr on pr.id = n.admin_id
  where n.user_id = p_user_id
  order by n.created_at desc
  limit 100;
end;
$function$;

revoke all on function public.admin_list_user_notes(uuid) from public, anon, authenticated;
grant execute on function public.admin_list_user_notes(uuid) to authenticated;

-- 2) طرد فوري من كل الأجهزة -----------------------------------------------------
-- يحذف جلسات GoTrue للمستخدم (sessions + refresh tokens). لا يمس غيره.
create or replace function public.admin_force_logout(
  p_user_id uuid,
  p_reason  text default null
)
returns integer
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_reason  text := nullif(btrim(coalesce(p_reason, '')), '');
  v_count   integer := 0;
  v_sessions integer := 0;
begin
  perform public.assert_admin();

  if p_user_id = auth.uid() then
    raise exception 'CANNOT_TARGET_SELF';
  end if;
  if not exists (select 1 from auth.users where id = p_user_id) then
    raise exception 'USER_NOT_FOUND';
  end if;

  -- نفس آلية admin_ban_user: سحب التجديد + حذف الجلسات + إشارة Realtime
  -- (profiles.session_revoked_at) فيخرج الجهاز خلال لحظات بلا انتظار انتهاء JWT.
  update auth.refresh_tokens
  set revoked = true
  where user_id::uuid = p_user_id;
  get diagnostics v_count = row_count;

  delete from auth.sessions where user_id = p_user_id;
  get diagnostics v_sessions = row_count;

  update public.profiles
  set session_revoked_at = now()
  where id = p_user_id;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (auth.uid(), 'force_logout', p_user_id,
          jsonb_build_object('reason', v_reason, 'sessions', v_sessions, 'refresh_tokens', v_count));

  -- type='broadcast' هو القناة العامة التي يعرضها التطبيق من metadata مباشرة
  -- (title/body) ويدفعها الإيدج بنفس النص — لا حاجة لمفتاح ترجمة جديد.
  insert into public.notifications (user_id, type, metadata)
  values (
    p_user_id,
    'broadcast',
    jsonb_build_object(
      'title', 'تم إنهاء جلستك من الإدارة',
      'body',  coalesce(v_reason, 'سجّل الدخول من جديد للمتابعة.')
    )
  );

  return greatest(v_sessions, v_count);
end;
$function$;

revoke all on function public.admin_force_logout(uuid, text) from public, anon, authenticated;
grant execute on function public.admin_force_logout(uuid, text) to authenticated;

-- 3) تغيير دور المستخدم ---------------------------------------------------------
create or replace function public.admin_set_role(
  p_user_id uuid,
  p_role    text,
  p_reason  text
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $function$
declare
  v_role   text := nullif(btrim(coalesce(p_role, '')), '');
  v_reason text := nullif(btrim(coalesce(p_reason, '')), '');
  v_old    text;
begin
  perform public.assert_admin();

  if p_user_id = auth.uid() then
    raise exception 'CANNOT_TARGET_SELF';
  end if;
  if v_role is null or v_role not in ('car_owner', 'provider', 'driver') then
    raise exception 'INVALID_ROLE';
  end if;
  if v_reason is null or char_length(v_reason) < 5 then
    raise exception 'REASON_REQUIRED';
  end if;

  select role::text into v_old from public.profiles where id = p_user_id for update;
  if not found then
    raise exception 'USER_NOT_FOUND';
  end if;
  if v_old = v_role then
    return;
  end if;

  update public.profiles set role = v_role::public.user_role, updated_at = now()
  where id = p_user_id;

  -- الدور الجديد قد يحتاج صفًا تابعًا: بلا صف providers لا يظهر مقدم الخدمة
  -- في الخريطة ولا يستقبل طلبات، فيبدو التغيير كأنه لم يحدث.
  if v_role = 'provider' then
    insert into public.providers (id, created_at) values (p_user_id, now())
    on conflict (id) do nothing;
  end if;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (auth.uid(), 'set_role', p_user_id,
          jsonb_build_object('from', v_old, 'to', v_role, 'reason', v_reason));

  insert into public.notifications (user_id, type, metadata)
  values (
    p_user_id,
    'broadcast',
    jsonb_build_object(
      'title', 'تغيّر نوع حسابك',
      'body',  case when v_role = 'provider'
                    then 'أصبح حسابك حساب مقدم خدمة. أكمل بيانات ورشتك والتخصصات لتبدأ استقبال الطلبات.'
                    else 'أصبح حسابك حساب صاحب سيارة. يمكنك طلب الخدمات الآن.' end
    )
  );
end;
$function$;

revoke all on function public.admin_set_role(uuid, text, text) from public, anon, authenticated;
grant execute on function public.admin_set_role(uuid, text, text) to authenticated;

-- 4) بحث سريع عن مستخدم (لوحة الأوامر) ------------------------------------------
create or replace function public.admin_user_search(
  p_search text default null,
  p_role   text default null,
  p_limit  int  default 20
)
returns table (
  user_id       uuid,
  full_name     text,
  phone_number  text,
  role          text,
  workshop_name text,
  is_online     boolean,
  banned        boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_q    text := nullif(btrim(coalesce(p_search, '')), '');
  v_role text := nullif(btrim(coalesce(p_role, '')), '');
  v_lim  int  := least(greatest(coalesce(p_limit, 20), 1), 50);
begin
  perform public.assert_admin();

  return query
  select p.id, p.full_name, p.phone_number, p.role::text, pw.workshop_name,
         coalesce(pw.is_online, false),
         exists (select 1 from auth.users u where u.id = p.id
                 and u.banned_until is not null and u.banned_until > now())
  from public.profiles p
  left join public.providers pw on pw.id = p.id
  where (v_role is null or p.role::text = v_role)
    and (v_q is null
         or p.full_name ilike '%' || v_q || '%'
         or p.phone_number ilike '%' || v_q || '%'
         or pw.workshop_name ilike '%' || v_q || '%')
  order by
    case when p.phone_number = v_q or p.full_name = v_q then 0 else 1 end,
    p.full_name nulls last
  limit v_lim;
end;
$function$;

revoke all on function public.admin_user_search(text, text, int) from public, anon, authenticated;
grant execute on function public.admin_user_search(text, text, int) to authenticated;

-- 5) الخط الزمني لمستخدم --------------------------------------------------------
-- أحداث التطبيق + أحداث الطلبات المعروفة، مرتبة زمنيًا. لا يقرأ رسائل ولا PII حر.
create or replace function public.admin_user_timeline(
  p_user_id uuid,
  p_limit   int default 100
)
returns table (
  at          timestamptz,
  kind        text,
  name        text,
  severity    text,
  duration_ms integer,
  http_status smallint,
  detail      jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_lim int := least(greatest(coalesce(p_limit, 100), 1), 300);
begin
  perform public.assert_admin();

  if not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'USER_NOT_FOUND';
  end if;

  return query
  select t.at, t.kind, t.name, t.severity, t.duration_ms, t.http_status, t.detail
  from (
    select e.created_at as at,
           e.kind,
           e.name,
           e.severity,
           e.duration_ms,
           e.http_status,
           e.detail
    from public.client_events e
    where e.user_id = p_user_id

    union all

    select o.created_at as at,
           'order'::text as kind,
           'إنشاء طلب'::text as name,
           'info'::text as severity,
           null::integer,
           null::smallint,
           jsonb_build_object('order_id', o.id, 'status', o.status::text,
                              'service_type_id', o.service_type_id)
    from public.orders o
    where o.car_owner_id = p_user_id or o.provider_id = p_user_id

    union all

    select o.updated_at as at,
           'order'::text as kind,
           ('طلب: ' || o.status::text) as name,
           'info'::text as severity,
           null::integer,
           null::smallint,
           jsonb_build_object('order_id', o.id, 'status', o.status::text)
    from public.orders o
    where (o.car_owner_id = p_user_id or o.provider_id = p_user_id)
      and o.updated_at > o.created_at + interval '1 minute'
  ) t
  order by t.at desc
  limit v_lim;
end;
$function$;

revoke all on function public.admin_user_timeline(uuid, int) from public, anon, authenticated;
grant execute on function public.admin_user_timeline(uuid, int) to authenticated;

-- 6) قمع التحويل داخل نافذة زمنية ------------------------------------------------
create or replace function public.admin_funnel(p_days int default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_days  int := least(greatest(coalesce(p_days, 30), 1), 365);
  v_since timestamptz := now() - make_interval(days => least(greatest(coalesce(p_days, 30), 1), 365));
  v_reg bigint; v_ver bigint; v_act bigint; v_ord bigint; v_done bigint; v_rated bigint;
begin
  perform public.assert_admin();

  select count(*) into v_reg from public.profiles where created_at > v_since;
  select count(*) into v_ver from public.profiles p
   where p.created_at > v_since and p.phone_verified_at is not null;
  select count(*) into v_act from public.profiles p
   where p.created_at > v_since
     and (exists (select 1 from public.page_views pv where pv.user_id = p.id and pv.entered_at > v_since)
          or exists (select 1 from public.client_events ce where ce.user_id = p.id and ce.created_at > v_since));
  select count(*) into v_ord from public.profiles p
   where p.created_at > v_since
     and exists (select 1 from public.orders o where o.car_owner_id = p.id and o.created_at > v_since);
  select count(*) into v_done from public.profiles p
   where p.created_at > v_since
     and exists (select 1 from public.orders o where o.car_owner_id = p.id
                 and o.status = 'completed' and o.created_at > v_since);
  select count(*) into v_rated from public.profiles p
   where p.created_at > v_since
     and exists (select 1 from public.ratings r where r.user_id = p.id and r.created_at > v_since);

  return jsonb_build_object(
    'days', v_days,
    'steps', jsonb_build_array(
      jsonb_build_object('key', 'registered',    'label', 'سجّل حسابًا',      'count', v_reg),
      jsonb_build_object('key', 'verified',      'label', 'وثّق الهاتف',      'count', v_ver),
      jsonb_build_object('key', 'active',        'label', 'استخدم التطبيق',   'count', v_act),
      jsonb_build_object('key', 'ordered',       'label', 'أنشأ طلبًا',       'count', v_ord),
      jsonb_build_object('key', 'completed',     'label', 'أتمّ طلبًا',       'count', v_done),
      jsonb_build_object('key', 'rated',         'label', 'قيّم التجربة',     'count', v_rated)
    )
  );
end;
$function$;

revoke all on function public.admin_funnel(int) from public, anon, authenticated;
grant execute on function public.admin_funnel(int) to authenticated;

-- 7) أفواج الاحتفاظ (حسب أسبوع التسجيل) -----------------------------------------
create or replace function public.admin_cohorts(p_weeks int default 8)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_weeks int := least(greatest(coalesce(p_weeks, 8), 2), 26);
begin
  perform public.assert_admin();

  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'week', to_char(c.week_start, 'YYYY-MM-DD'),
             'size', c.size,
             'w1', c.w1, 'w2', c.w2, 'w3', c.w3, 'w4', c.w4
           ) order by c.week_start)
    from (
      select date_trunc('week', p.created_at) as week_start,
             count(*) as size,
             count(*) filter (where exists (
               select 1 from public.client_events e
               where e.user_id = p.id
                 and e.created_at >= date_trunc('week', p.created_at) + interval '7 days'
                 and e.created_at <  date_trunc('week', p.created_at) + interval '14 days'
             )) as w1,
             count(*) filter (where exists (
               select 1 from public.client_events e
               where e.user_id = p.id
                 and e.created_at >= date_trunc('week', p.created_at) + interval '14 days'
                 and e.created_at <  date_trunc('week', p.created_at) + interval '21 days'
             )) as w2,
             count(*) filter (where exists (
               select 1 from public.client_events e
               where e.user_id = p.id
                 and e.created_at >= date_trunc('week', p.created_at) + interval '21 days'
                 and e.created_at <  date_trunc('week', p.created_at) + interval '28 days'
             )) as w3,
             count(*) filter (where exists (
               select 1 from public.client_events e
               where e.user_id = p.id
                 and e.created_at >= date_trunc('week', p.created_at) + interval '28 days'
                 and e.created_at <  date_trunc('week', p.created_at) + interval '35 days'
             )) as w4
      from public.profiles p
      where p.created_at > now() - make_interval(weeks => v_weeks)
      group by 1
    ) c
  ), '[]'::jsonb);
end;
$function$;

revoke all on function public.admin_cohorts(int) from public, anon, authenticated;
grant execute on function public.admin_cohorts(int) to authenticated;

-- 8) دورة حياة المستخدمين --------------------------------------------------------
create or replace function public.admin_lifecycle()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  perform public.assert_admin();

  return (
    with last_seen as (
      select p.id, p.created_at,
             greatest(
               p.created_at,
               coalesce((select max(e.created_at) from public.client_events e where e.user_id = p.id), p.created_at),
               coalesce((select max(pv.entered_at) from public.page_views pv where pv.user_id = p.id), p.created_at),
               coalesce((select max(o.updated_at) from public.orders o
                          where o.car_owner_id = p.id or o.provider_id = p.id), p.created_at)
             ) as at,
             exists (select 1 from auth.users u where u.id = p.id
                     and u.banned_until is not null and u.banned_until > now()) as banned
      from public.profiles p
    )
    select jsonb_build_object(
      'active_2d',  count(*) filter (where at > now() - interval '2 days'),
      'new_7d',     count(*) filter (where at > now() - interval '7 days'),
      'drifting',   count(*) filter (where at <= now() - interval '7 days' and at > now() - interval '30 days'),
      'dormant',    count(*) filter (where at <= now() - interval '30 days'),
      'banned',     count(*) filter (where banned),
      'total',      count(*)
    )
    from last_seen
  );
end;
$function$;

revoke all on function public.admin_lifecycle() from public, anon, authenticated;
grant execute on function public.admin_lifecycle() to authenticated;

-- 9) قمع الشاشات داخل التطبيق ----------------------------------------------------
create or replace function public.admin_screen_funnel(p_days int default 7)
returns table (
  screen   text,
  users    bigint,
  visits   bigint,
  avg_sec  numeric,
  last_seen timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_days int := least(greatest(coalesce(p_days, 7), 1), 90);
begin
  perform public.assert_admin();

  return query
  select e.name as screen,
         count(distinct e.user_id) as users,
         coalesce(sum(e.occurrences), 0)::bigint as visits,
         round(avg(e.duration_ms)::numeric / 1000, 1) as avg_sec,
         max(e.created_at) as last_seen
  from public.client_events e
  where e.kind = 'page'
    and e.created_at > now() - make_interval(days => v_days)
  group by e.name
  order by visits desc
  limit 60;
end;
$function$;

revoke all on function public.admin_screen_funnel(int) from public, anon, authenticated;
grant execute on function public.admin_screen_funnel(int) to authenticated;

-- 10) تجميع الأخطاء --------------------------------------------------------------
create or replace function public.admin_error_groups(p_days int default 7)
returns table (
  name          text,
  events        bigint,
  users         bigint,
  first_seen    timestamptz,
  last_seen     timestamptz,
  sample_detail jsonb
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_days int := least(greatest(coalesce(p_days, 7), 1), 90);
begin
  perform public.assert_admin();

  return query
  select e.name,
         coalesce(sum(e.occurrences), 0)::bigint as events,
         count(distinct e.user_id) as users,
         min(e.created_at),
         max(e.created_at),
         (array_agg(e.detail order by e.created_at desc))[1]
  from public.client_events e
  where e.severity = 'error'
    and e.created_at > now() - make_interval(days => v_days)
  group by e.name
  order by events desc
  limit 50;
end;
$function$;

revoke all on function public.admin_error_groups(int) from public, anon, authenticated;
grant execute on function public.admin_error_groups(int) to authenticated;

-- 11) سجل تدقيق الأدمن -----------------------------------------------------------
create or replace function public.admin_audit_feed(p_limit int default 50)
returns table (
  id          uuid,
  admin_name  text,
  action      text,
  target_id   uuid,
  target_name text,
  details     jsonb,
  created_at  timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
declare
  v_lim int := least(greatest(coalesce(p_limit, 50), 1), 200);
begin
  perform public.assert_admin();

  return query
  select a.id, ap.full_name, a.action, a.target_user_id, tp.full_name, a.details, a.created_at
  from public.admin_audit_log a
  left join public.profiles ap on ap.id = a.admin_id
  left join public.profiles tp on tp.id = a.target_user_id
  order by a.created_at desc
  limit v_lim;
end;
$function$;

revoke all on function public.admin_audit_feed(int) from public, anon, authenticated;
grant execute on function public.admin_audit_feed(int) to authenticated;

-- 12) صحة النظام -----------------------------------------------------------------
create or replace function public.admin_system_health()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  perform public.assert_admin();

  return jsonb_build_object(
    'db_size',        pg_size_pretty(pg_database_size(current_database())),
    'users_total',    (select count(*) from public.profiles),
    'stuck_orders',   (select count(*) from public.orders
                        where status = 'confirmed' and updated_at < now() - interval '2 hours'),
    'active_orders',  (select count(*) from public.orders
                        where status in ('pending','priced','confirmed','awaiting_completion')),
    'open_reports',   (select count(*) from public.order_reports where status = 'open'),
    'open_tickets',   (select count(*) from public.support_tickets where status = 'open'),
    'frozen_accounts',(select count(*) from public.profiles where frozen_at is not null),
    'events_24h',     (select coalesce(sum(occurrences), 0) from public.client_events
                        where created_at > now() - interval '24 hours'),
    'errors_24h',     (select coalesce(sum(occurrences), 0) from public.client_events
                        where severity = 'error' and created_at > now() - interval '24 hours'),
    'generated_at',   now()
  );
end;
$function$;

revoke all on function public.admin_system_health() from public, anon, authenticated;
grant execute on function public.admin_system_health() to authenticated;

-- 13) الطلبات الحية (غرفة عمليات) -----------------------------------------------
create or replace function public.admin_live_orders()
returns table (
  id             uuid,
  service        text,
  status         text,
  owner_name     text,
  provider_name  text,
  created_at     timestamptz,
  updated_at     timestamptz,
  age_minutes    int,
  stale          boolean
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  perform public.assert_admin();

  return query
  select o.id,
         st.name_ar,
         o.status::text,
         op.full_name,
         pp.full_name,
         o.created_at,
         o.updated_at,
         (extract(epoch from (now() - o.created_at)) / 60)::int,
         (o.updated_at < now() - interval '30 minutes')
  from public.orders o
  left join public.service_types st on st.id = o.service_type_id
  left join public.profiles op on op.id = o.car_owner_id
  left join public.profiles pp on pp.id = o.provider_id
  where o.status in ('pending','priced','confirmed','awaiting_completion')
  order by o.updated_at asc
  limit 100;
end;
$function$;

revoke all on function public.admin_live_orders() from public, anon, authenticated;
grant execute on function public.admin_live_orders() to authenticated;

commit;

-- =============================================================================
-- فحص بعد التنفيذ — نفّذ هذا الاستعلام منفصلًا وتوقّع 18 صفًا، كلها موجودة:
--
-- select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--  where n.nspname = 'public' and p.proname in (
--   'log_client_events','admin_client_events','admin_client_events_overview',
--   'cleanup_client_events','admin_add_user_note','admin_list_user_notes',
--   'admin_force_logout','admin_set_role','admin_user_search','admin_user_timeline',
--   'admin_funnel','admin_cohorts','admin_lifecycle','admin_screen_funnel',
--   'admin_error_groups','admin_audit_feed','admin_system_health','admin_live_orders')
--  order by 1;
--
-- المتوقع: 18 دالة (كل صف اسم واحد). جدول client_events وجدول admin_user_notes
-- جديدان، و pg_cron فيه وظيفة cleanup-client-events.
-- لو ظهر خطأ USER_NOT_FOUND أثناء التنفيذ فهو من استدعاء تجريبي وليس من الملف.
-- =============================================================================
