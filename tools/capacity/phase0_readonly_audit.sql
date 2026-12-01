-- =============================================================================
-- المرحلة 0 — تدقيق السعة (READ ONLY بالكامل)
--
-- ملاحظة مهمة: SQL Editor في لوحة Supabase بيعرض نتيجة آخر statement بس،
-- فمش ممكن تشغل ملف فيه 12 قسم دفعة واحدة (هيرجعلك فاضي بسبب rollback).
-- عشان كده الملف مقسوم 3 أقسام تشغيل مستقلة — كل واحد لصقة منفصلة،
-- وكل واحد بيرجع نتيجة واحدة كاملة (شبكة واحدة).
--
--   RUN 1: الأقسام 1، 2، 4، 5، 6، 7، 8، 10، 11، 12
--   RUN 2: القسم 3 (أعلى الاستعلامات — لو وقع قولّي وأنا أعدّل الـ schema)
--   RUN 3: القسم 9 (EXPLAIN ANALYZE — أهم قسم، 4 خطط في شبكة واحدة)
--
-- كل الأوامر read-only: transaction للقراءة فقط + جداول مؤقتة فقط + rollback.
-- =============================================================================


-- ############################################################################
-- ############################     RUN 1     #################################
-- ############################################################################

begin transaction read only;

create temp table cap_out (section text, item text, value text) on commit drop;

-- §1) الإصدار + الإضافات المهمة
insert into cap_out
select '1.meta', 'pg_version', current_setting('server_version')
union all
select '1.meta', 'ext:' || e.extname, e.extversion || ' @ ' || n.nspname
  from pg_extension e
  join pg_namespace n on n.oid = e.extnamespace
 where e.extname in ('pg_stat_statements', 'pg_cron', 'pg_net',
                     'earthdistance', 'cube', 'pgcrypto', 'postgis');

-- §2) حجم القاعدة كاملة (الحد الأقصى في Free = 500 MB) + أكبر 25 جدول
insert into cap_out
select '2.size', 'DATABASE TOTAL', pg_size_pretty(pg_database_size(current_database()));

insert into cap_out
select '2.size', c.relname,
       format('est_rows=%s total=%s heap=%s idx=%s',
              c.reltuples::bigint,
              pg_size_pretty(pg_total_relation_size(c.oid)),
              pg_size_pretty(pg_relation_size(c.oid)),
              pg_size_pretty(pg_indexes_size(c.oid)))
  from pg_class c
  join pg_namespace n on n.oid = c.relnamespace
 where n.nspname = 'public' and c.relkind = 'r'
 order by pg_total_relation_size(c.oid) desc
 limit 25;

-- §4) الفهارس الموجودة على الجداول الساخنة
insert into cap_out
select '4.index', tablename, indexname || '  ::  ' || indexdef
  from pg_indexes
 where schemaname = 'public'
   and tablename in ('orders', 'notifications', 'ratings', 'order_events',
                     'order_live_locations', 'order_provider_location_points',
                     'providers', 'provider_units', 'profiles', 'sms_send_logs')
 order by tablename, indexname;

-- §5) الفهارس الغائبة (الفرضيات)
insert into cap_out
select '5.missing', k, v::text
  from (values
    ('orders(car_owner_id, created_at DESC) — سجل المالك',
     exists (select 1 from pg_indexes where schemaname = 'public' and tablename = 'orders'
              and indexdef ilike '%(car_owner_id, created_at%')),
    ('orders(respond_deadline) — مسح الطلبات المعلقة كل دقيقة',
     exists (select 1 from pg_indexes where schemaname = 'public' and tablename = 'orders'
              and indexdef ilike '%respond_deadline%')),
    ('ratings(provider_id, …) — أي فهرس يخدم تجميع التقييمات',
     exists (select 1 from pg_indexes where schemaname = 'public' and tablename = 'ratings'
              and indexdef ilike '%(provider_id%'))
  ) t(k, v);

-- §6) مهام pg_cron الحية (معزولة: لو الصلاحية مختلفة بنسجّل الخطأ كصف مش نوقف الكل)
do $blk$
begin
  insert into cap_out
  select '6.cron', 'job:' || jobid::text,
         format('sched=%s active=%s db=%s :: %s',
                schedule, active, database,
                substring(regexp_replace(command, '\s+', ' ', 'g'), 1, 100))
    from cron.job
   order by jobid;
exception when others then
  insert into cap_out values ('6.cron', 'error', SQLERRM);
end $blk$;

do $blk$
begin
  insert into cap_out
  select '6.cron_runs', 'job:' || jobid::text,
         format('runs_7d=%s avg_s=%s max_s=%s fails=%s',
                count(*),
                round(avg(extract(epoch from (end_time - start_time))), 2),
                max(extract(epoch from (end_time - start_time))),
                count(*) filter (where status = 'failed'))
    from cron.job_run_details
   where start_time > now() - interval '7 days'
   group by jobid
   order by jobid;
exception when others then
  insert into cap_out values ('6.cron_runs', 'error', SQLERRM);
end $blk$;

-- §7) حدود SMS الحية (إعدادات فقط — لا أسرار)
insert into cap_out
select '7.sms', key, value::text || '   —   ' || note
  from public.sms_cap_config
 order by key;

-- §8) أحجام البيانات الفعلية
insert into cap_out
select '8.counts', t, n::text
  from (
    select 'orders' as t, count(*) as n from public.orders
    union all select 'ratings', count(*) from public.ratings
    union all select 'providers', count(*) from public.providers
    union all select 'profiles', count(*) from public.profiles
    union all select 'notifications', count(*) from public.notifications
    union all select 'order_events', count(*) from public.order_events
    union all select 'provider_specializations', count(*) from public.provider_specializations
    union all select 'sms_send_logs', count(*) from public.sms_send_logs
  ) s;

-- §10) حالة Realtime الحية (معزولة)
do $blk$
begin
  insert into cap_out
  select '10.realtime', 'subscriptions', count(*)::text
    from realtime.subscription;
  insert into cap_out
  select '10.realtime', 'distinct_users', count(distinct claims ->> 'sub')::text
    from realtime.subscription
   where claims ->> 'sub' is not null;
exception when others then
  insert into cap_out values ('10.realtime', 'error', SQLERRM);
end $blk$;

-- §11) اتصالات القاعدة الآن + السقف
insert into cap_out
select '11.conn', 'now',
       format('active=%s idle=%s total=%s max_connections=%s active_over_5s=%s',
              count(*) filter (where state = 'active'),
              count(*) filter (where state = 'idle'),
              count(*),
              current_setting('max_connections'),
              count(*) filter (where state = 'active' and query_start < now() - interval '5 seconds'))
  from pg_stat_activity
 where datname = current_database();

-- §12) استعلامات شغالة طويلة (لقطة) + أقفال
insert into cap_out
select '12.slow', 'pid:' || pid::text,
       format('running_for=%s :: %s',
              now() - query_start,
              substring(regexp_replace(query, '\s+', ' ', 'g'), 1, 80))
  from pg_stat_activity
 where datname = current_database()
   and state = 'active'
   and query_start < now() - interval '2 seconds'
 order by query_start
 limit 10;

insert into cap_out
select '12.locks', mode, count(*)::text
  from pg_locks
 group by mode
 order by count(*) desc;

-- النتيجة النهائية: شبكة واحدة فيها كل الأقسام فوق
select section, item, value from cap_out order by section, item;

rollback;


-- ############################################################################
-- ############################     RUN 2     #################################
-- ############################################################################
-- أعلى 20 استعلامًا بالزمن الكلي (pg_stat_statements).
-- لو رجع خطأ "relation does not exist" — ابعتلي الخطأ وأنا أعدّل الـ schema.

begin transaction read only;

select substring(regexp_replace(query, '\s+', ' ', 'g'), 1, 130) as query_snippet,
       calls,
       round(total_exec_time::numeric, 1)  as total_ms,
       round(mean_exec_time::numeric, 2)   as mean_ms,
       round((100 * total_exec_time / nullif(sum(total_exec_time) over (), 0))::numeric, 1) as pct_of_total,
       round((shared_blks_hit + shared_blks_read)::numeric / nullif(calls, 0), 1) as blocks_per_call,
       rows
  from extensions.pg_stat_statements
 where dbid = (select oid from pg_database where datname = current_database())
 order by total_exec_time desc
 limit 20;

rollback;


-- ############################################################################
-- ############################     RUN 3     #################################
-- ############################################################################
-- خطط EXPLAIN ANALYZE للمسارات الساخنة — 4 خطط في شبكة واحدة.
-- كل خطة معزولة: لو واحدة وقعت بتظهر كصف ERROR بدل ما توقف الباقي.

begin transaction read only;

create temp table cap_plan (step text, lineno int, line text) on commit drop;

-- 9a) الكشف (أثقل دالة): القاهرة
do $blk$
declare r record; i int := 0;
begin
  for r in execute $q$
    explain (analyze, buffers, format text)
    select * from public.get_nearest_providers(30.0444, 31.2357, null::text, 20037508::double precision)
  $q$
  loop
    i := i + 1;
    insert into cap_plan values ('9a.nearest_providers', i, r."QUERY PLAN");
  end loop;
exception when others then
  insert into cap_plan values ('9a.nearest_providers', 0, 'ERROR: ' || SQLERRM);
end $blk$;

-- 9b) سجل طلبات المالك (أكتر مالك عنده طلبات)
do $blk$
declare r record; i int := 0;
begin
  for r in execute $q$
    explain (analyze, buffers, format text)
    select * from public.orders
     where car_owner_id = (select car_owner_id from public.orders
                            where car_owner_id is not null
                            group by car_owner_id
                            order by count(*) desc
                            limit 1)
     order by created_at desc
     limit 20
  $q$
  loop
    i := i + 1;
    insert into cap_plan values ('9b.owner_history', i, r."QUERY PLAN");
  end loop;
exception when others then
  insert into cap_plan values ('9b.owner_history', 0, 'ERROR: ' || SQLERRM);
end $blk$;

-- 9c) فحص إلغاء الطلبات المعلقة (يشتغل كل دقيقة عبر cron)
do $blk$
declare r record; i int := 0;
begin
  for r in execute $q$
    explain (analyze, buffers, format text)
    select id from public.orders
     where status = 'pending'
       and (respond_deadline is not null and respond_deadline < now()
            or respond_deadline is null and created_at < now() - interval '5 minutes')
  $q$
  loop
    i := i + 1;
    insert into cap_plan values ('9c.pending_scan', i, r."QUERY PLAN");
  end loop;
exception when others then
  insert into cap_plan values ('9c.pending_scan', 0, 'ERROR: ' || SQLERRM);
end $blk$;

-- 9d) عداد إتاحة المزوّد (يتكرر كل 15 ث لكل مزوّد متصل)
do $blk$
declare r record; i int := 0;
begin
  for r in execute $q$
    explain (analyze, buffers, format text)
    select * from public.provider_availability_snapshot(
      (select id from public.providers order by created_at desc limit 1)
    )
  $q$
  loop
    i := i + 1;
    insert into cap_plan values ('9d.availability_snapshot', i, r."QUERY PLAN");
  end loop;
exception when others then
  insert into cap_plan values ('9d.availability_snapshot', 0, 'ERROR: ' || SQLERRM);
end $blk$;

select step, lineno, line from cap_plan order by step, lineno;

rollback;

-- =============================================================================
-- ابعتلي نتائج RUN 1 + RUN 2 + RUN 3 كما هي.
-- بعدها هعاير capacity_config بأرقام حقيقية وأجهز سيناريو k6 للمرحلة 2.
-- =============================================================================
