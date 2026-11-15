-- ============================================================================
-- Admin activity tracking — per-user behaviour read model.
--
-- Threat model: هذه الدوال تقرأ بيانات حساسة (مواعيد تسجيل الدخول، نشاط
-- الدخول، بلاغات، تحذيرات، رسائل SMS) لكل المستخدمين. لذلك:
--   * SECURITY DEFINER + search_path = '' (لا حقن عبر search_path).
--   * assert_admin() أول سطر — يشترط جلسة aal2 لعضو في جدول admins.
--   * revoke من public/anon، grant لـ authenticated فقط (والتحقق الداخلي
--     هو الفيصل)، حتى لا يستطيع عضو أدمن بـ aal1 الوصول.
--   * الدوال STABLE فقط — قراءة محضة، لا كتابة.
--
-- _activity_stats: المجمِّع المشترك (بدون assert_admin) — التنفيذ مسحوب من كل
--   الأدوار عدا مالك الدالة و service_role، فلا يُستدعى إلا من داخل دوال
--   SECURITY DEFINER أو من الـ Edge Function بمفتاح الخدمة.
-- admin_activity_overview: جدول كل المستخدمين بدرجة نشاط (شاشة النشاط).
-- admin_user_activity: تفصيل نشاط مستخدم واحد (drawer المستخدم).
-- ============================================================================

create or replace function public._activity_stats(
  p_from timestamptz,
  p_to   timestamptz
)
returns table (
  uid                      uuid,
  views                    bigint,
  minutes                  numeric,
  active_days              bigint,
  last_view_at             timestamptz,
  orders_owner             bigint,
  orders_provider          bigint,
  completed                bigint,
  cancelled                bigint,
  rejected_by_provider     bigint,
  sos_orders               bigint,
  reports_filed            bigint,
  reports_against          bigint,
  reports_against_confirmed bigint,
  warnings_count           bigint,
  tickets_count            bigint,
  tickets_open             bigint,
  sms_total                bigint,
  sms_failed               bigint,
  ratings_received_count   bigint,
  ratings_received_avg     numeric,
  ratings_given_count      bigint,
  ratings_given_avg        numeric,
  last_order_at            timestamptz
)
language sql
stable
security definer
set search_path to ''
as $function$
  with pv as (
    select p.user_id as uid,
           count(*) as views,
           round(coalesce(sum(p.duration_sec), 0) / 60.0, 1) as minutes,
           count(distinct (p.entered_at at time zone 'Africa/Cairo')::date) as active_days,
           max(p.entered_at) as last_view_at
    from public.page_views p
    where p.entered_at between p_from and p_to
    group by p.user_id
  ),
  ord as (
    select u.uid,
           count(*) filter (where u.as_owner) as orders_owner,
           count(*) filter (where not u.as_owner) as orders_provider,
           count(*) filter (where u.status = 'completed') as completed,
           count(*) filter (where u.status = 'cancelled') as cancelled,
           count(*) filter (where not u.as_owner and u.status = 'rejected_by_provider') as rejected_by_provider,
           count(*) filter (where u.is_sos) as sos_orders,
           max(u.created_at) as last_order_at
    from (
      select o.car_owner_id as uid, true as as_owner, o.status, o.created_at, o.is_sos
      from public.orders o
      where o.car_owner_id is not null
        and o.created_at between p_from and p_to
      union all
      select o.provider_id, false, o.status, o.created_at, o.is_sos
      from public.orders o
      where o.provider_id is not null
        and o.created_at between p_from and p_to
    ) u
    group by u.uid
  ),
  rep as (
    select x.uid,
           count(*) filter (where x.filed) as reports_filed,
           count(*) filter (where not x.filed) as reports_against,
           count(*) filter (where not x.filed and x.status = 'confirmed') as reports_against_confirmed
    from (
      select r.reporter_id as uid, true as filed, r.status
      from public.order_reports r
      where r.reporter_id is not null
        and r.created_at between p_from and p_to
      union all
      select r.accused_id, false, r.status
      from public.order_reports r
      where r.accused_id is not null
        and r.created_at between p_from and p_to
    ) x
    group by x.uid
  ),
  warn as (
    select w.user_id as uid, count(*) as warnings_count
    from public.account_warnings w
    where w.created_at between p_from and p_to
    group by w.user_id
  ),
  tix as (
    select t.user_id as uid,
           count(*) as tickets_count,
           count(*) filter (where t.status = 'open') as tickets_open
    from public.support_tickets t
    where t.created_at between p_from and p_to
    group by t.user_id
  ),
  sms as (
    select s.user_id as uid,
           count(*) as sms_total,
           count(*) filter (where s.result = 'failed') as sms_failed
    from public.sms_send_logs s
    where s.user_id is not null
      and s.created_at between p_from and p_to
    group by s.user_id
  ),
  rat as (
    select x.uid,
           count(*) filter (where x.received) as recv_count,
           round((avg(x.rating) filter (where x.received))::numeric, 2) as recv_avg,
           count(*) filter (where not x.received) as given_count,
           round((avg(x.rating) filter (where not x.received))::numeric, 2) as given_avg
    from (
      select r.provider_id as uid, true as received, r.rating
      from public.ratings r
      where r.provider_id is not null
        and r.created_at between p_from and p_to
      union all
      select r.user_id, false, r.rating
      from public.ratings r
      where r.user_id is not null
        and r.created_at between p_from and p_to
    ) x
    group by x.uid
  ),
  uids as (
    select p.uid from pv p
    union select o.uid from ord o
    union select r.uid from rep r
    union select w.uid from warn w
    union select t.uid from tix t
    union select s.uid from sms s
    union select x.uid from rat x
  )
  select
    u.uid,
    coalesce(pv.views, 0)::bigint                    as views,
    coalesce(pv.minutes, 0)::numeric                 as minutes,
    coalesce(pv.active_days, 0)::bigint              as active_days,
    pv.last_view_at,
    coalesce(ord.orders_owner, 0)::bigint            as orders_owner,
    coalesce(ord.orders_provider, 0)::bigint         as orders_provider,
    coalesce(ord.completed, 0)::bigint               as completed,
    coalesce(ord.cancelled, 0)::bigint               as cancelled,
    coalesce(ord.rejected_by_provider, 0)::bigint    as rejected_by_provider,
    coalesce(ord.sos_orders, 0)::bigint              as sos_orders,
    coalesce(rep.reports_filed, 0)::bigint           as reports_filed,
    coalesce(rep.reports_against, 0)::bigint         as reports_against,
    coalesce(rep.reports_against_confirmed, 0)::bigint as reports_against_confirmed,
    coalesce(warn.warnings_count, 0)::bigint         as warnings_count,
    coalesce(tix.tickets_count, 0)::bigint           as tickets_count,
    coalesce(tix.tickets_open, 0)::bigint            as tickets_open,
    coalesce(sms.sms_total, 0)::bigint               as sms_total,
    coalesce(sms.sms_failed, 0)::bigint              as sms_failed,
    coalesce(rat.recv_count, 0)::bigint              as ratings_received_count,
    rat.recv_avg                                     as ratings_received_avg,
    coalesce(rat.given_count, 0)::bigint             as ratings_given_count,
    rat.given_avg                                    as ratings_given_avg,
    ord.last_order_at
  from uids u
  left join pv   on pv.uid   = u.uid
  left join ord  on ord.uid  = u.uid
  left join rep  on rep.uid  = u.uid
  left join warn on warn.uid = u.uid
  left join tix  on tix.uid  = u.uid
  left join sms  on sms.uid  = u.uid
  left join rat  on rat.uid  = u.uid;
$function$;

revoke all on function public._activity_stats(timestamptz, timestamptz) from public;
revoke all on function public._activity_stats(timestamptz, timestamptz) from anon;
revoke all on function public._activity_stats(timestamptz, timestamptz) from authenticated;
grant execute on function public._activity_stats(timestamptz, timestamptz) to service_role;

-- ---------------------------------------------------------------------------
-- Activity overview: صف لكل مستخدم بنوافذ نشاطه + درجة نشاط قابلة للترتيب.
-- activity_score = مشاهدات + (دقايق × 2) + (طلبات × 10) + (تذاكر × 3)
--                  + (بلاغات قدّمها × 2). مؤشر فرز فقط، ليس حكمًا على الحساب.
-- p_sort: activity (افتراضي) | recent | risk.
-- ---------------------------------------------------------------------------
create or replace function public.admin_activity_overview(
  p_from      timestamptz default null,
  p_to        timestamptz default null,
  p_page      integer     default 1,
  p_page_size integer     default 25,
  p_role      text        default null,
  p_search    text        default null,
  p_sort      text        default 'activity'
)
returns table (
  user_id          uuid,
  full_name        text,
  phone_number     text,
  role             text,
  workshop_name    text,
  is_online        boolean,
  banned           boolean,
  views            bigint,
  minutes          numeric,
  active_days      bigint,
  orders_owner     bigint,
  orders_provider  bigint,
  completed        bigint,
  cancelled        bigint,
  reports_filed    bigint,
  reports_against  bigint,
  warnings_count   bigint,
  tickets_count    bigint,
  sms_count        bigint,
  last_activity_at timestamptz,
  activity_score   numeric,
  total_count      bigint
)
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_from   timestamptz := coalesce(p_from, now() - interval '7 days');
  v_to     timestamptz := coalesce(p_to, now());
  v_page   int := greatest(coalesce(p_page, 1), 1);
  v_size   int := least(greatest(coalesce(p_page_size, 25), 1), 100);
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
  v_digits text;
  v_role   public.user_role;
  v_sort   text := case when p_sort in ('activity', 'recent', 'risk') then p_sort else 'activity' end;
begin
  perform public.assert_admin();

  if v_search is not null then
    v_digits := nullif(regexp_replace(v_search, '[^0-9]', '', 'g'), '');
  end if;

  v_role := case
    when coalesce(p_role, '') in ('car_owner', 'provider')
    then p_role::public.user_role
  end;

  return query
  with stats as (
    select * from public._activity_stats(v_from, v_to)
  ),
  base as (
    select
      pr.id as uid,
      pr.full_name,
      pr.phone_number,
      pr.role::text as role_text,
      pw.workshop_name,
      pw.is_online,
      (au.banned_until is not null and au.banned_until > now()) as banned,
      coalesce(s.views, 0)::bigint as views,
      coalesce(s.minutes, 0) as minutes,
      coalesce(s.active_days, 0)::bigint as active_days,
      coalesce(s.orders_owner, 0)::bigint as orders_owner,
      coalesce(s.orders_provider, 0)::bigint as orders_provider,
      coalesce(s.completed, 0)::bigint as completed,
      coalesce(s.cancelled, 0)::bigint as cancelled,
      coalesce(s.reports_filed, 0)::bigint as reports_filed,
      coalesce(s.reports_against, 0)::bigint as reports_against,
      coalesce(s.warnings_count, 0)::bigint as warnings_count,
      coalesce(s.tickets_count, 0)::bigint as tickets_count,
      coalesce(s.sms_total, 0)::bigint as sms_count,
      greatest(s.last_view_at, s.last_order_at, au.last_sign_in_at) as last_activity_at,
      (
        coalesce(s.views, 0)
        + coalesce(s.minutes, 0) * 2
        + (coalesce(s.orders_owner, 0) + coalesce(s.orders_provider, 0)) * 10
        + coalesce(s.tickets_count, 0) * 3
        + coalesce(s.reports_filed, 0) * 2
      )::numeric as activity_score
    from public.profiles pr
    left join public.providers pw on pw.id = pr.id
    left join auth.users au on au.id = pr.id
    left join stats s on s.uid = pr.id
    where (v_role is null or pr.role = v_role)
      and (
        v_search is null
        or pr.full_name ilike '%' || v_search || '%'
        or pr.email     ilike '%' || v_search || '%'
        or pw.workshop_name ilike '%' || v_search || '%'
        or (
          v_digits is not null
          and (
            regexp_replace(pr.phone_number, '[^0-9]', '', 'g') like '%' || v_digits || '%'
            or (
              pr.national_id is not null
              and translate(
                    pr.national_id,
                    '٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹',
                    '01234567890123456789'
                  ) like '%' || v_digits || '%'
            )
          )
        )
      )
  )
  select
    b.uid,
    b.full_name,
    b.phone_number,
    b.role_text,
    b.workshop_name,
    b.is_online,
    b.banned,
    b.views,
    b.minutes,
    b.active_days,
    b.orders_owner,
    b.orders_provider,
    b.completed,
    b.cancelled,
    b.reports_filed,
    b.reports_against,
    b.warnings_count,
    b.tickets_count,
    b.sms_count,
    b.last_activity_at,
    b.activity_score,
    count(*) over () as total_count
  from base b
  order by
    case when v_sort = 'recent' then b.last_activity_at end desc nulls last,
    case when v_sort = 'risk' then (b.reports_against * 5 + b.warnings_count * 5) end desc nulls last,
    b.activity_score desc,
    b.uid
  limit v_size
  offset (v_page - 1) * v_size;
end;
$function$;

revoke all on function public.admin_activity_overview(timestamptz, timestamptz, integer, integer, text, text, text) from public;
revoke all on function public.admin_activity_overview(timestamptz, timestamptz, integer, integer, text, text, text) from anon;
grant execute on function public.admin_activity_overview(timestamptz, timestamptz, integer, integer, text, text, text)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- Per-user detail (drawer): counters + آخر العناصر لكل مصدر.
-- ---------------------------------------------------------------------------
create or replace function public.admin_user_activity(
  p_user_id uuid,
  p_from    timestamptz default null,
  p_to      timestamptz default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path to ''
as $function$
declare
  v_from timestamptz := coalesce(p_from, now() - interval '30 days');
  v_to   timestamptz := coalesce(p_to, now());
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
    'from', v_from,
    'to', v_to,
    'account', jsonb_build_object(
      'joined_at',         (select created_at from public.profiles where id = p_user_id),
      'last_sign_in_at',   (select last_sign_in_at from auth.users where id = p_user_id),
      'banned_until',      (select banned_until from auth.users where id = p_user_id),
      'is_online',         (select is_online from public.providers where id = p_user_id),
      'language',          (select language from public.profiles where id = p_user_id),
      'phone_verified_at', (select phone_verified_at from public.profiles where id = p_user_id)
    ),

    -- الوقت داخل التطبيق كما يرصده ScreenTimeService (page_views).
    'engagement', (
      select jsonb_build_object(
        'views',       count(*),
        'minutes',     coalesce(round(sum(pv.duration_sec) / 60.0, 1), 0),
        'active_days', count(distinct (pv.entered_at at time zone 'Africa/Cairo')::date),
        'first_seen',  min(pv.entered_at),
        'last_seen',   max(pv.entered_at),
        'top_screens', coalesce((
          select jsonb_agg(
                   jsonb_build_object('screen', t.screen, 'views', t.v, 'minutes', t.m)
                   order by t.v desc
                 )
          from (
            select pv2.screen,
                   count(*) as v,
                   round(coalesce(sum(pv2.duration_sec), 0) / 60.0, 1) as m
            from public.page_views pv2
            where pv2.user_id = p_user_id
              and pv2.entered_at between v_from and v_to
            group by pv2.screen
            order by count(*) desc
            limit 8
          ) t
        ), '[]'::jsonb)
      )
      from public.page_views pv
      where pv.user_id = p_user_id
        and pv.entered_at between v_from and v_to
    ),

    'orders_as_owner', (
      select jsonb_build_object(
        'total',                count(*),
        'pending',              count(*) filter (where o.status = 'pending'),
        'priced',               count(*) filter (where o.status = 'priced'),
        'confirmed',            count(*) filter (where o.status = 'confirmed'),
        'completed',            count(*) filter (where o.status = 'completed'),
        'cancelled',            count(*) filter (where o.status = 'cancelled'),
        'rejected_by_owner',    count(*) filter (where o.status = 'rejected_by_owner'),
        'rejected_by_provider', count(*) filter (where o.status = 'rejected_by_provider'),
        'sos',                  count(*) filter (where o.is_sos),
        'avg_price',            round(avg(o.offered_price)::numeric, 2)
      )
      from public.orders o
      where o.car_owner_id = p_user_id
        and o.created_at between v_from and v_to
    ),

    'orders_as_provider', (
      select jsonb_build_object(
        'total',                count(*),
        'pending',              count(*) filter (where o.status = 'pending'),
        'priced',               count(*) filter (where o.status = 'priced'),
        'confirmed',            count(*) filter (where o.status = 'confirmed'),
        'completed',            count(*) filter (where o.status = 'completed'),
        'cancelled',            count(*) filter (where o.status = 'cancelled'),
        'rejected_by_owner',    count(*) filter (where o.status = 'rejected_by_owner'),
        'rejected_by_provider', count(*) filter (where o.status = 'rejected_by_provider'),
        'sos',                  count(*) filter (where o.is_sos),
        'avg_price',            round(avg(o.offered_price)::numeric, 2)
      )
      from public.orders o
      where o.provider_id = p_user_id
        and o.created_at between v_from and v_to
    ),

    'price_revisions', jsonb_build_object(
      'as_provider', (
        select jsonb_build_object(
          'total',     count(*),
          'approved',  count(*) filter (where r.status = 'approved'),
          'rejected',  count(*) filter (where r.status = 'rejected'),
          'avg_delta', round(avg(r.new_price - r.old_price)::numeric, 2)
        )
        from public.order_price_revisions r
        where r.provider_id = p_user_id
          and r.created_at between v_from and v_to
      ),
      'on_own_orders', (
        select count(*)
        from public.order_price_revisions r
        join public.orders o on o.id = r.order_id
        where o.car_owner_id = p_user_id
          and r.created_at between v_from and v_to
      )
    ),

    'sos', jsonb_build_object(
      'as_owner', (
        select count(*)
        from public.orders o
        where o.car_owner_id = p_user_id
          and o.is_sos
          and o.created_at between v_from and v_to
      ),
      'offered_as_provider', (
        select count(*)
        from public.sos_dispatches d
        where d.provider_id = p_user_id
          and d.offered_at between v_from and v_to
      ),
      'accepted_as_provider', (
        select count(*)
        from public.sos_dispatches d
        where d.provider_id = p_user_id
          and d.outcome = 'accepted'
          and d.responded_at between v_from and v_to
      )
    ),

    'ratings', jsonb_build_object(
      'given', (
        select jsonb_build_object(
          'count', count(*),
          'avg',   round(avg(r.rating)::numeric, 2)
        )
        from public.ratings r
        where r.user_id = p_user_id
          and r.created_at between v_from and v_to
      ),
      'received', (
        select jsonb_build_object(
          'count', count(*),
          'avg',   round(avg(r.rating)::numeric, 2)
        )
        from public.ratings r
        where r.provider_id = p_user_id
          and r.created_at between v_from and v_to
      )
    ),

    'reports', jsonb_build_object(
      'filed', (
        select jsonb_build_object(
          'total',     count(*),
          'open',      count(*) filter (where r.status = 'open'),
          'confirmed', count(*) filter (where r.status = 'confirmed'),
          'dismissed', count(*) filter (where r.status = 'dismissed')
        )
        from public.order_reports r
        where r.reporter_id = p_user_id
          and r.created_at between v_from and v_to
      ),
      'against', (
        select jsonb_build_object(
          'total',     count(*),
          'open',      count(*) filter (where r.status = 'open'),
          'confirmed', count(*) filter (where r.status = 'confirmed'),
          'dismissed', count(*) filter (where r.status = 'dismissed')
        )
        from public.order_reports r
        where r.accused_id = p_user_id
          and r.created_at between v_from and v_to
      ),
      'recent_filed', (
        select coalesce(jsonb_agg(jsonb_build_object(
          'id', t.id, 'category', t.category, 'status', t.status,
          'order_id', t.order_id, 'created_at', t.created_at
        ) order by t.created_at desc), '[]'::jsonb)
        from (
          select r.id, r.category, r.status, r.order_id, r.created_at
          from public.order_reports r
          where r.reporter_id = p_user_id
            and r.created_at between v_from and v_to
          order by r.created_at desc
          limit 10
        ) t
      ),
      'recent_against', (
        select coalesce(jsonb_agg(jsonb_build_object(
          'id', t.id, 'category', t.category, 'status', t.status,
          'order_id', t.order_id, 'created_at', t.created_at,
          'reporter_name', t.reporter_name
        ) order by t.created_at desc), '[]'::jsonb)
        from (
          select r.id, r.category, r.status, r.order_id, r.created_at,
                 pr.full_name as reporter_name
          from public.order_reports r
          left join public.profiles pr on pr.id = r.reporter_id
          where r.accused_id = p_user_id
            and r.created_at between v_from and v_to
          order by r.created_at desc
          limit 10
        ) t
      )
    ),

    'warnings', jsonb_build_object(
      'total', (
        select count(*)
        from public.account_warnings w
        where w.user_id = p_user_id
          and w.created_at between v_from and v_to
      ),
      'recent', (
        select coalesce(jsonb_agg(jsonb_build_object(
          'id', t.id, 'kind', t.kind, 'category', t.category,
          'message', t.message, 'created_at', t.created_at
        ) order by t.created_at desc), '[]'::jsonb)
        from (
          select w.id, w.kind, w.category, w.message, w.created_at
          from public.account_warnings w
          where w.user_id = p_user_id
            and w.created_at between v_from and v_to
          order by w.created_at desc
          limit 10
        ) t
      )
    ),

    'tickets', jsonb_build_object(
      'total', (
        select count(*)
        from public.support_tickets s
        where s.user_id = p_user_id
          and s.created_at between v_from and v_to
      ),
      'open', (
        select count(*)
        from public.support_tickets s
        where s.user_id = p_user_id
          and s.status = 'open'
          and s.created_at between v_from and v_to
      ),
      'recent', (
        select coalesce(jsonb_agg(jsonb_build_object(
          'id', t.id, 'kind', t.kind, 'category', t.category,
          'subject', t.subject, 'status', t.status, 'created_at', t.created_at
        ) order by t.created_at desc), '[]'::jsonb)
        from (
          select s.id, s.kind, s.category, s.subject, s.status, s.created_at
          from public.support_tickets s
          where s.user_id = p_user_id
            and s.created_at between v_from and v_to
          order by s.created_at desc
          limit 10
        ) t
      )
    ),

    'notifications', (
      select jsonb_build_object(
        'total',  count(*),
        'unread', count(*) filter (where n.is_read = false)
      )
      from public.notifications n
      where n.user_id = p_user_id
        and n.created_at between v_from and v_to
    ),

    -- result: sent | failed | rejected (cap) | dryrun — انظر send-sms-hook.
    'sms', (
      select jsonb_build_object(
        'total',    count(*),
        'sent',     count(*) filter (where s.result = 'sent'),
        'failed',   count(*) filter (where s.result = 'failed'),
        'rejected', count(*) filter (where s.result = 'rejected'),
        'last_at',  max(s.created_at)
      )
      from public.sms_send_logs s
      where s.user_id = p_user_id
        and s.created_at between v_from and v_to
    ),

    'events', jsonb_build_object(
      'total', (
        select count(*)
        from public.order_events e
        where e.actor_id = p_user_id
          and e.created_at between v_from and v_to
      ),
      'recent', (
        select coalesce(jsonb_agg(jsonb_build_object(
          'id', t.id, 'order_id', t.order_id, 'event', t.event,
          'reason', t.reason, 'created_at', t.created_at
        ) order by t.created_at desc), '[]'::jsonb)
        from (
          select e.id, e.order_id, e.event, e.reason, e.created_at
          from public.order_events e
          where e.actor_id = p_user_id
            and e.created_at between v_from and v_to
          order by e.created_at desc
          limit 10
        ) t
      )
    )
  );
end;
$function$;

revoke all on function public.admin_user_activity(uuid, timestamptz, timestamptz) from public;
revoke all on function public.admin_user_activity(uuid, timestamptz, timestamptz) from anon;
grant execute on function public.admin_user_activity(uuid, timestamptz, timestamptz)
  to authenticated, service_role;
