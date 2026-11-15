-- ============================================================================
-- Weekly AI operations report (Gemini) — تقارير أسبوعية عن نشاط المستخدمين.
--
-- Threat model:
--   * التقرير يحتوي بيانات شخصية كاملة (اسم/موبايل/رقم قومي/عناوين) مرسلة
--     لطرف ثالث (Google Gemini). لذلك:
--       - الملفات تُخزَّن في bucket خاص بلا أي policy للمستخدمين؛ قراءة
--         الأدمن فقط عبر is_admin() (aal2).
--       - جدول admin_ai_reports: RLS + FORCE بلا أي policy، وكل الصلاحيات
--         مسحوبة من anon/authenticated — الوصول فقط عبر دوال SECURITY DEFINER
--         (assert_admin) أو service_role (الـ Edge Function).
--       - مفتاح Gemini يعيش كسر في Edge Functions فقط — لا يُخزَّن هنا أبدًا.
--   * admin_activity_export مسحوبة من authenticated: تُستدعى حصريًا من
--     service_role بواسطة weekly-activity-report.
--   * الـ AI يرشّح فقط؛ الحظر يبقى إجراءً يدويًا مسجلًا في admin_audit_log.
-- ============================================================================

-- 1) جدول التقارير ------------------------------------------------------------
create table if not exists public.admin_ai_reports (
  id               uuid primary key default gen_random_uuid(),
  period_from      timestamptz not null,
  period_to        timestamptz not null,
  status           text not null default 'running'
                     check (status in ('running', 'done', 'failed')),
  model            text,
  files            jsonb not null default '{}'::jsonb,
  report           jsonb,
  error            text,
  users_count      integer,
  complaints_count integer,
  orders_count     integer,
  token_count      integer,
  created_at       timestamptz not null default now(),
  finished_at      timestamptz
);

create index if not exists admin_ai_reports_created_idx
  on public.admin_ai_reports (created_at desc);

alter table public.admin_ai_reports enable row level security;
alter table public.admin_ai_reports force  row level security;
revoke all on table public.admin_ai_reports from public, anon, authenticated;
grant select, insert, update, delete on table public.admin_ai_reports to service_role;

-- 2) ملفات التقرير في bucket خاص -------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'weekly-reports', 'weekly-reports', false, 10485760,
  array['text/csv', 'text/plain', 'application/json']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- الأدمن فقط (is_admin يشترط aal2) يقرأ ملفات التقارير. لا سياسة كتابة:
-- الرفع يتم بمفتاح الخدمة من الـ Edge Function فقط.
drop policy if exists "Weekly report admin read" on storage.objects;
create policy "Weekly report admin read"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'weekly-reports'
  and public.is_admin()
);

-- 3) تصدير نشاط النافذة كاملةً (service_role فقط) --------------------------------
--    يرجع users + complaints + orders كـ JSON؛ الـ Edge Function تحوّلهم CSV
--    وترسلهم للـ Gemini. لا assert_admin هنا لأن المتصل هو مفتاح الخدمة.
create or replace function public.admin_activity_export(
  p_from timestamptz default null,
  p_to   timestamptz default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_from timestamptz := coalesce(p_from, now() - interval '7 days');
  v_to   timestamptz := coalesce(p_to, now());
begin
  return jsonb_build_object(
    'from', v_from,
    'to', v_to,
    'generated_at', now(),

    'users', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'user_id',                   pr.id,
        'full_name',                 pr.full_name,
        'phone_number',              pr.phone_number,
        'national_id',               pr.national_id,
        'role',                      pr.role::text,
        'workshop_name',             pw.workshop_name,
        'is_online',                 pw.is_online,
        'joined_at',                 pr.created_at,
        'last_sign_in_at',           au.last_sign_in_at,
        'banned_until',              au.banned_until,
        'views',                     coalesce(s.views, 0),
        'minutes',                   coalesce(s.minutes, 0),
        'active_days',               coalesce(s.active_days, 0),
        'orders_owner',              coalesce(s.orders_owner, 0),
        'orders_provider',           coalesce(s.orders_provider, 0),
        'completed',                 coalesce(s.completed, 0),
        'cancelled',                 coalesce(s.cancelled, 0),
        'rejected_by_provider',      coalesce(s.rejected_by_provider, 0),
        'sos_orders',                coalesce(s.sos_orders, 0),
        'reports_filed',             coalesce(s.reports_filed, 0),
        'reports_against',           coalesce(s.reports_against, 0),
        'reports_against_confirmed', coalesce(s.reports_against_confirmed, 0),
        'warnings',                  coalesce(s.warnings_count, 0),
        'tickets_total',             coalesce(s.tickets_count, 0),
        'tickets_open',              coalesce(s.tickets_open, 0),
        'sms_total',                 coalesce(s.sms_total, 0),
        'sms_failed',                coalesce(s.sms_failed, 0),
        'ratings_received_count',    coalesce(s.ratings_received_count, 0),
        'ratings_received_avg',      s.ratings_received_avg,
        'ratings_given_count',       coalesce(s.ratings_given_count, 0),
        'ratings_given_avg',         s.ratings_given_avg,
        'last_activity_at',          greatest(s.last_view_at, s.last_order_at, au.last_sign_in_at)
      ) order by pr.created_at), '[]'::jsonb)
      from public.profiles pr
      left join public.providers pw on pw.id = pr.id
      left join auth.users au on au.id = pr.id
      left join public._activity_stats(v_from, v_to) s on s.uid = pr.id
    ),

    'complaints', (
      select coalesce(jsonb_agg(x.obj order by x.created_at desc), '[]'::jsonb)
      from (
        select r.created_at,
               jsonb_build_object(
                 'source',        'order_report',
                 'id',            r.id,
                 'created_at',    r.created_at,
                 'status',        r.status,
                 'category',      r.category,
                 'body',          r.body,
                 'reporter_name', rp.full_name,
                 'reporter_role', r.reporter_role,
                 'accused_name',  ap.full_name,
                 'accused_role',  r.accused_role,
                 'order_id',      r.order_id,
                 'admin_note',    r.admin_note,
                 'decided_at',    r.decided_at
               ) as obj
        from public.order_reports r
        left join public.profiles rp on rp.id = r.reporter_id
        left join public.profiles ap on ap.id = r.accused_id
        where r.created_at between v_from and v_to
        union all
        select t.created_at,
               jsonb_build_object(
                 'source',        'support_ticket',
                 'id',            t.id,
                 'created_at',    t.created_at,
                 'status',        t.status,
                 'kind',          t.kind,
                 'category',      t.category,
                 'subject',       t.subject,
                 'body',          t.body,
                 'user_name',     up.full_name,
                 'user_role',     t.user_role,
                 'contact_name',  t.contact_name,
                 'contact_phone', t.contact_phone,
                 'replied_at',    t.replied_at
               )
        from public.support_tickets t
        left join public.profiles up on up.id = t.user_id
        where t.created_at between v_from and v_to
      ) x
    ),

    'orders', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id',             o.id,
        'created_at',     o.created_at,
        'status',         o.status::text,
        'service',        st.name_ar,
        'owner_name',     op.full_name,
        'provider_name',  pp.full_name,
        'offered_price',  o.offered_price,
        'currency',       o.currency,
        'is_sos',         o.is_sos,
        'address_text',   o.address_text,
        'eta_minutes',    o.eta_minutes,
        'notes',          o.notes,
        'provider_notes', o.provider_notes,
        'auto_cancel',    o.auto_cancel
      ) order by o.created_at desc), '[]'::jsonb)
      from public.orders o
      left join public.service_types st on st.id = o.service_type_id
      left join public.profiles op on op.id = o.car_owner_id
      left join public.profiles pp on pp.id = o.provider_id
      where o.created_at between v_from and v_to
    ),

    'totals', jsonb_build_object(
      'users',      (select count(*) from public.profiles),
      'complaints', (
        (select count(*) from public.order_reports r where r.created_at between v_from and v_to)
        + (select count(*) from public.support_tickets t where t.created_at between v_from and v_to)
      ),
      'orders',     (select count(*) from public.orders o where o.created_at between v_from and v_to)
    )
  );
end;
$function$;

revoke all on function public.admin_activity_export(timestamptz, timestamptz) from public;
revoke all on function public.admin_activity_export(timestamptz, timestamptz) from anon;
revoke all on function public.admin_activity_export(timestamptz, timestamptz) from authenticated;
grant execute on function public.admin_activity_export(timestamptz, timestamptz) to service_role;

-- 4) قراءة التقارير من اللوحة ----------------------------------------------------
create or replace function public.admin_list_ai_reports(
  p_page      integer default 1,
  p_page_size integer default 20
)
returns table (
  id               uuid,
  period_from      timestamptz,
  period_to        timestamptz,
  status           text,
  model            text,
  files            jsonb,
  summary          text,
  users_count      integer,
  complaints_count integer,
  orders_count     integer,
  created_at       timestamptz,
  finished_at      timestamptz,
  total_count      bigint
)
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_page int := greatest(coalesce(p_page, 1), 1);
  v_size int := least(greatest(coalesce(p_page_size, 20), 1), 100);
begin
  perform public.assert_admin();

  return query
  select r.id,
         r.period_from,
         r.period_to,
         r.status,
         r.model,
         r.files,
         r.report ->> 'summary',
         r.users_count,
         r.complaints_count,
         r.orders_count,
         r.created_at,
         r.finished_at,
         count(*) over () as total_count
  from public.admin_ai_reports r
  order by r.created_at desc
  limit v_size
  offset (v_page - 1) * v_size;
end;
$function$;

revoke all on function public.admin_list_ai_reports(integer, integer) from public;
revoke all on function public.admin_list_ai_reports(integer, integer) from anon;
grant execute on function public.admin_list_ai_reports(integer, integer) to authenticated, service_role;

create or replace function public.admin_get_ai_report(p_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v jsonb;
begin
  perform public.assert_admin();

  select to_jsonb(r) into v from public.admin_ai_reports r where r.id = p_id;
  if v is null then
    raise exception 'REPORT_NOT_FOUND';
  end if;
  return v;
end;
$function$;

revoke all on function public.admin_get_ai_report(uuid) from public;
revoke all on function public.admin_get_ai_report(uuid) from anon;
grant execute on function public.admin_get_ai_report(uuid) to authenticated, service_role;
