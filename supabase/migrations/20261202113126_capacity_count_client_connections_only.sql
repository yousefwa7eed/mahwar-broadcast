-- إصلاح مقياس اتصالات قاعدة البيانات (SW-01).
--
-- المشكلة: كان collect_capacity_snapshot() يعدّ كل صفوف pg_stat_activity
-- (بما فيها العمليات الخلفية: walwriter, checkpointer, archiver,
-- background writer, autovacuum launcher, logical replication launcher,
-- pg_cron launcher, pg_net worker) كـ «اتصالات مستخدمة» رغم أنها لا تستهلك
-- أي جزء من سقف max_connections للاتصالات المباشرة. النتيجة: قراءة مرتفعة
-- بشكل دائم وتنبيه SMS كاذب عند تجاوز 50% بينما الاستخدام الحقيقي منخفض.
--
-- الإصلاح: عدّ الاتصالات من نوع backend_type = 'client backend' فقط — وهي
-- فعلاً الجلسات المحسوبة ضد سقف الاتصالات (PostgREST, storage, realtime,
-- واتصالات الأدوات). العمليات الخلفية و pg_net workers تُستبعَد.
--
-- Fix: db_connections must count only real client sessions; background
-- processes do not consume the max_connections budget.

create or replace function public.collect_capacity_snapshot()
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_subs   int;
  v_users  int;
  v_conn   int;
  v_max    int;
  v_active int;
  v_slow   int;
begin
  begin
    select count(*), count(distinct claims ->> 'sub')
      into v_subs, v_users
      from realtime.subscription;
  exception when others then
    v_subs := null;
    v_users := null;
  end;

  select count(*) filter (where backend_type = 'client backend'),
         count(*) filter (where backend_type = 'client backend'
                            and state = 'active'
                            and query_start < now() - interval '2 seconds'),
         count(*) filter (where backend_type = 'client backend'),
         current_setting('max_connections')::int
    into v_active, v_slow, v_conn, v_max
    from pg_stat_activity
   where datname = current_database();

  insert into public.capacity_snapshots
    (db_size_bytes, cron_details_bytes, realtime_subscriptions, realtime_users,
     db_connections, db_max_connections, active_queries, slow_queries)
  values
    (pg_database_size(current_database()),
     pg_total_relation_size('cron.job_run_details'::regclass),
     v_subs, v_users, v_conn, v_max, v_active, v_slow);

  delete from public.capacity_snapshots
   where captured_at < now() - interval '14 days';
end;
$function$;
