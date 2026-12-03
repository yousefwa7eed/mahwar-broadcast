-- =============================================================================
-- Phase 8 — قياس التخزين والترافيك واستدعاءات الدوال داخل نظام السعة.
--
-- قبل الترحيلة دي النظام كان بيقيس 3 طبقات من جوه القاعدة بس:
--   db_size_bytes / realtime_connections / db_connections.
-- التلاتة الباقية (storage_bytes / edge_invocations_month / egress_bytes_month)
-- كانت متسجلة في capacity_config بحدودها لكن capacity_layers_now() كانت
-- بترجعها NULL فمش بتوصل للتنبيهات. الترحيلة بتقيسها فعليًا:
--
--   * storage_bytes — مجموع (metadata->>'size') من storage.objects (مباشر).
--   * edge_invocations_month — عدد صفوف function_edge_logs في سجلات البوابة.
--   * egress_bytes_month — مجموع response.headers.content_length في
--     edge_logs/function_edge_logs/storage_logs/auth_logs.
--     (حد أدنى متحفظ: الاستجابات المضغوطة chunked/websocket مش بتظهر فيه.)
--
-- المزامنة: دالة بتقرأ Vault وبتسحب نافذة 26 ساعة كل 10 دقايق وتكتب دلاء
-- ساعية idempotent في capacity_usage_hourly — تصمد أمام انقطاع مؤقت لأن
-- اللوجات محفوظة 24 ساعة بس وتتغطى النافذة من أول تشغيل ناجح.
--
-- التوكن (PAT) مش موجود في الملف ده ولا في cron.job.command:
-- بيتكتب مرة واحدة في Supabase Vault باسم 'capacity_usage_pat'
-- والدالة بتقرأه وقت التشغيل. مفيش أي سر أو رقم هاتف بيتسجل هنا.
-- =============================================================================

-- 1) عدادات الاستخدام الساعية (من سجلات البوابة)
create table if not exists public.capacity_usage_hourly (
  hour_start        timestamptz primary key,
  edge_invocations  bigint not null default 0,
  egress_bytes      bigint not null default 0,
  synced_at         timestamptz not null default now()
);

alter table public.capacity_usage_hourly enable row level security;
alter table public.capacity_usage_hourly force row level security;
revoke all on public.capacity_usage_hourly from public, anon, authenticated;

-- 2) percent-encoding بسيط لمعامل sql (المدخل ASCII ثابت من عندنا)
create or replace function public.capacity_urlencode(p text)
returns text
language sql
immutable
set search_path to ''
as $$
  select coalesce(string_agg(
           case when c ~ '^[A-Za-z0-9._~-]$' then c
                else '%' || upper(lpad(to_hex(ascii(c)), 2, '0')) end,
           '' order by i), '')
    from regexp_split_to_table(p, '') with ordinality as t(c, i)
   where c <> ''
$$;
revoke all on function public.capacity_urlencode(text) from public, anon, authenticated;

-- 3) مزامنة سجلات البوابة عبر Management API (pg_net) — كل 10 دقايق
create or replace function public.capacity_usage_sync()
returns jsonb
language plpgsql
security definer
set search_path to ''
as $$
declare
  v_state     jsonb;
  v_pending   bigint;
  v_fired_at  timestamptz;
  v_pat       text;
  v_new_id    bigint;
  r           record;
  body        jsonb;
  elem        jsonb;
  v_rows      int := 0;
begin
  select coalesce(value, '{}'::jsonb) into v_state
    from public.runtime_config where key = 'capacity_usage_sync';
  v_state   := coalesce(v_state, '{}'::jsonb);
  v_pending := nullif(v_state ->> 'pending_request_id', '')::bigint;
  v_fired_at := nullif(v_state ->> 'fired_at', '')::timestamptz;

  -- (أ) ابتلاع رد المزامنة السابقة إن كان قد وصل.
  if v_pending is not null then
    if v_fired_at is not null and now() - v_fired_at > interval '40 minutes' then
      -- pg_net ضاعت منه الدفعة — نتخطاها ونطلق من جديد.
      v_state := v_state || jsonb_build_object('error', 'response_lost', 'error_at', now());
      v_pending := null;
    else
      select id, status_code, content into r
        from net._http_response where id = v_pending;
      if found then
        if r.status_code = 200 then
          begin
            body := r.content::jsonb;
          exception when others then
            body := null;
          end;
          if body is not null
             and (body ->> 'error') is null
             and jsonb_typeof(body -> 'result') = 'array' then
            for elem in select * from jsonb_array_elements(body -> 'result') loop
              if coalesce(elem ->> 'h', '') <> '' then
                insert into public.capacity_usage_hourly
                  (hour_start, edge_invocations, egress_bytes, synced_at)
                values (
                  to_timestamp((elem ->> 'h')::bigint),
                  coalesce((elem ->> 'inv')::bigint, 0),
                  coalesce((elem ->> 'bytes')::bigint, 0),
                  now())
                on conflict (hour_start) do update
                   set edge_invocations = excluded.edge_invocations,
                       egress_bytes     = excluded.egress_bytes,
                       synced_at        = now();
                v_rows := v_rows + 1;
              end if;
            end loop;
            delete from public.capacity_usage_hourly
             where hour_start < now() - interval '100 days';
            v_state := v_state || jsonb_build_object('last_ok_at', now(), 'error', null);
          else
            v_state := v_state || jsonb_build_object(
              'error', coalesce(body ->> 'error', 'bad_body'), 'error_at', now());
          end if;
        else
          v_state := v_state || jsonb_build_object(
            'error', 'http_' || r.status_code, 'error_at', now());
        end if;
        delete from net._http_response where id = v_pending;
        v_state := v_state || jsonb_build_object('pending_request_id', null, 'fired_at', null);
        v_pending := null;
      else
        -- الرد لسه في الطريق — نستنى الدورة الجاية بدون إطلاق جديد.
        insert into public.runtime_config (key, value)
        values ('capacity_usage_sync', v_state)
        on conflict (key) do update set value = excluded.value, updated_at = now();
        return v_state || jsonb_build_object('skipped', 'response_in_flight', 'rows', 0);
      end if;
    end if;
  end if;

  -- (ب) قراءة التوكن من Vault — لا يُسجل ولا يظهر في أي مكان.
  select nullif(decrypted_secret, '') into v_pat
    from vault.decrypted_secrets where name = 'capacity_usage_pat' limit 1;
  if v_pat is null then
    v_state := v_state || jsonb_build_object('error', 'pat_missing', 'error_at', now());
    insert into public.runtime_config (key, value)
    values ('capacity_usage_sync', v_state)
    on conflict (key) do update set value = excluded.value, updated_at = now();
    return v_state || jsonb_build_object('rows', v_rows);
  end if;

  -- (ج) سحب نافذة 26 ساعة: دلو ساعي + عدد الاستدعاءات + بايتات الخروج.
  v_new_id := net.http_get(
    url := 'https://api.supabase.com/v1/projects/trgesfzojaoirutkkfcs/analytics/endpoints/logs'
        || '?iso_timestamp_start=' || to_char(now() - interval '26 hours', 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
        || '&iso_timestamp_end='   || to_char(now(), 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
        || '&sql=' || public.capacity_urlencode(
             'SELECT toUnixTimestamp(toStartOfHour(timestamp)) AS h, '
          || 'countIf(source = ''function_edge_logs'') AS inv, '
          || 'sum(toUInt64OrZero(log_attributes[''response.headers.content_length''])) AS bytes '
          || 'FROM logs WHERE source IN (''edge_logs'',''function_edge_logs'',''storage_logs'',''auth_logs'') '
          || 'GROUP BY h ORDER BY h'),
    headers := jsonb_build_object(
      'Authorization', 'Bearer ' || v_pat,
      'Accept', 'application/json'),
    timeout_milliseconds := 15000
  );

  v_state := v_state || jsonb_build_object(
    'pending_request_id', v_new_id,
    'fired_at', now(),
    'last_fire_at', now());

  insert into public.runtime_config (key, value)
  values ('capacity_usage_sync', v_state)
  on conflict (key) do update set value = excluded.value, updated_at = now();

  return v_state || jsonb_build_object('rows', v_rows, 'request_id', v_new_id);
end;
$$;
revoke all on function public.capacity_usage_sync() from public, anon, authenticated;

-- 4) الطبقات الستة كلها مقاسة (الناقص بيظهر NULL بدل صفر كاذب)
create or replace function public.capacity_layers_now()
returns table(layer text, limit_value numeric, current_value numeric, pct numeric)
language plpgsql
security definer
set search_path to ''
as $$
declare
  v          jsonb;
  m          timestamptz := date_trunc('month', now());
  v_storage  numeric;
  v_n        bigint;
  v_edge     numeric;
  v_egress   numeric;
begin
  select coalesce(
           (select to_jsonb(s) from public.capacity_snapshots s
             order by captured_at desc limit 1),
           '{}'::jsonb)
    into v;

  begin
    select coalesce(sum(nullif(metadata ->> 'size', '')::bigint), 0)
      into v_storage
      from storage.objects;
  exception when others then
    v_storage := null;
  end;

  select count(*),
         coalesce(sum(edge_invocations), 0),
         coalesce(sum(egress_bytes), 0)
    into v_n, v_edge, v_egress
    from public.capacity_usage_hourly
   where hour_start >= m;
  if v_n = 0 then
    v_edge   := null;
    v_egress := null;
  end if;

  return query
    select c.metric_key,
           c.limit_value,
           x.val,
           round(100.0 * x.val / c.limit_value, 2)
      from public.capacity_config c
      left join lateral (
        select case c.metric_key
                 when 'db_size_bytes'         then (v ->> 'db_size_bytes')::numeric
                 when 'realtime_connections'  then (v ->> 'realtime_subscriptions')::numeric
                 when 'db_connections'        then (v ->> 'db_connections')::numeric
                 when 'storage_bytes'         then v_storage
                 when 'edge_invocations_month' then v_edge
                 when 'egress_bytes_month'    then v_egress
               end
      ) x(val) on true;
end;
$$;
revoke all on function public.capacity_layers_now() from public, anon, authenticated;

-- 5) الجدولة — كل 10 دقايق (نافذة 26 ساعة تغطي تأخر/انقطاع أطول منها)
do $$
begin
  perform cron.unschedule('capacity-usage-sync');
exception when others then
  null;
end $$;

select cron.schedule(
  'capacity-usage-sync',
  '*/10 * * * *',
  'select public.capacity_usage_sync();'
);
