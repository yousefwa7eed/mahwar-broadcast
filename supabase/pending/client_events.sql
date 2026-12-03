-- =============================================================================
-- ⚠️ مُستوعب بالكامل في supabase/pending/admin_control_center.sql — لا تنفّذ هذا
--    الملف. نُفّذ admin_control_center.sql فقط (يحوي client_events + كل
--    دوال admin_* الجديدة داخل transaction واحد). يبقى هنا للسجل فقط.
-- =============================================================================
-- لم تُطبَّق بعد — بانتظار موافقة المالك على DDL في الإنتاج.
-- عند التطبيق: انقل الملف إلى supabase/migrations/<النسخة الحقيقية>_client_events.sql
-- وسجّل النسخة في supabase/migrations_live.json (شغّل tools/check_migrations.mjs
-- --update-baseline بعد التطبيق).
--
-- أحداث التطبيق (client_events): قناة واحدة يعرف بها المالك كل ما يمرّ به
-- المستخدم من تعثّر — تحميل بطيء، فشل 5xx، طرد غير مقصود من الجلسة، وأخطاء
-- Dart غير القاتلة. الهدف: يرى المشكلة قبل أن تصل كشكوى.
--
-- نموذج التهديد / لماذا هكذا:
--   * الأحداث قابلة للإغراق، فالكتابة عبر دالة SECURITY DEFINER واحدة:
--     تتحقق من كل حقل، تخبط الأسماء بطول 120 حرفًا، تحصر detail بحجم،
--     وتفرض ميزانية ساعة لكل مستخدم (600 صف/ساعة) والصمت عند التجاوز —
--     لا رسالة خطأ تُزعج التطبيق ولا تكتب التطبيق بنفسه أبدًا.
--   * الجدول RLS + FORCE بلا أي policy وبلا أي صلاحية مباشرة (نفس نمط جداول
--     الأدمن): المستخدم لا يقرأ أحداثه ولا أحداث غيره، والإدارة تقرأ عبر
--     admin_client_events* المحميين بـ assert_admin (يشترط aal2).
--   * لا معلومة شخصية داخل الحقول: الاسم/الوسم بنية تقنية فقط (rpc/اسم،
--     route/اسم، خطأ/نوع)، والمفتاح التفصيلي أرقام وحالات — لا نصوص حرة.
--   * retention: 30 يومًا فقط ثم حذف يومي — أثر للمعالجة لا أرشيف دائم.
-- =============================================================================

begin;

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

alter table public.client_events enable row level security;
alter table public.client_events force row level security;

-- لا policy واحدة عن قصد: الوصول كله عبر الدوال أدناه.
revoke all on table public.client_events from public, anon, authenticated;

-- 1) كتابة الأعميل: دفعة أحداث مجمّعة (كل عنصر توقيع مع occurrences) -----------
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
  -- قبل الدخول لا هوية تُربط بها الأحداث: صمت تام بدل استهلاك حصة anon.
  if v_uid is null then
    return 0;
  end if;

  if p_events is null or jsonb_typeof(p_events) <> 'array' then
    return 0;
  end if;

  -- ميزانية الساعة: أحداث مكررة تُجمَّع على العميل قبل الإرسال، فهذا السقف
  -- لا يمسّ الاستخدام الطبيعي لكنه يمنع حلقة إعادة محاولة من ملء الجدول.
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
grant execute on function public.log_client_events(jsonb, text, text, text)
  to authenticated;

-- 2) قراءة الأدمن: قائمة أحداث مصفّاة + عدّاد كلي ------------------------------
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

revoke all on function public.admin_client_events(int, text, text, text, int, int)
  from public, anon;
grant execute on function public.admin_client_events(int, text, text, text, int, int)
  to authenticated, service_role;

-- 3) ملخص الأدمن: أرقام الصفحة + أكثر التوقيعات تكرارًا ------------------------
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
  v_days     int := least(greatest(coalesce(p_days, 7), 1), 90);
  v_since    timestamptz := now() - make_interval(days => v_days);
  v_stats    jsonb;
  v_top      jsonb;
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

-- 4) احتفاظ 30 يومًا — دالة الكرون وحدها ---------------------------------------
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

revoke execute on function public.cleanup_client_events()
  from public, anon, authenticated;

select cron.schedule(
  'cleanup-client-events',
  '25 2 * * *',
  'select public.cleanup_client_events();'
);

commit;
