-- =============================================================================
-- Capacity Phase 6/7 — SMS escalation + self-heal level.
--
-- Why: the gauge is passive; the owner wants a phone alert BEFORE the Free
-- project hits a wall, and a server-side lever that degrades politely.
--
-- What runs every 5 minutes (capacity-alert-evaluator):
--   * capacity_layers_now()           — per-layer utilisation from the latest snapshot
--   * evaluate_capacity_alerts()      — decides: (1) optional self-heal level
--     (only when runtime_config('self_heal').enabled = true), (2) one SMS per
--     layer+band per cooldown, max sms_per_day (Cairo day), delivered through
--     pg_net -> send-capacity-alert (x-order-event-secret).
--   * get_runtime_levers()            — the single read-path a client may use
--     later (poll_multiplier + level). No PII, no phone, no config secrets.
--
-- Never touches orders/money/closure. The phone lives in runtime_config, which
-- is RLS-FORCE with zero policies and no grants.
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 1) Settings
-- ----------------------------------------------------------------------------
insert into public.runtime_config (key, value) values
  ('capacity_alert', jsonb_build_object(
     'phone', '01554775966',
     'sms_per_day', 20,
     'cooldown_minutes', 60,
     'min_band', 'yellow'
   ))
on conflict (key) do nothing;

update public.runtime_config
   set value = value || '{"poll_multiplier": 1}'::jsonb,
       updated_at = now()
 where key = 'self_heal' and not (value ? 'poll_multiplier');

-- ----------------------------------------------------------------------------
-- 2) capacity_layers_now() — the one place that maps snapshot columns to
--    config metrics, shared by the RPC and the evaluator.
-- ----------------------------------------------------------------------------
create or replace function public.capacity_layers_now()
returns table (layer text, limit_value numeric, current_value numeric, pct numeric)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v jsonb;
begin
  select coalesce(
           (select to_jsonb(s) from public.capacity_snapshots s
             order by captured_at desc limit 1),
           '{}'::jsonb)
    into v;

  return query
    select c.metric_key,
           c.limit_value,
           x.val,
           round(100.0 * x.val / c.limit_value, 2)
      from public.capacity_config c
      left join lateral (
        select case c.metric_key
                 when 'db_size_bytes'        then (v ->> 'db_size_bytes')::numeric
                 when 'realtime_connections'  then (v ->> 'realtime_subscriptions')::numeric
                 when 'db_connections'        then (v ->> 'db_connections')::numeric
               end
      ) x(val) on true;
end;
$$;

revoke all on function public.capacity_layers_now() from public, anon, authenticated;

-- ----------------------------------------------------------------------------
-- 3) admin_capacity_snapshot() rebuilt on top of capacity_layers_now()
--    (same payload contract as before, same ACL).
-- ----------------------------------------------------------------------------
create or replace function public.admin_capacity_snapshot()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_latest  jsonb := '{}'::jsonb;
  v_trend   jsonb;
  v_layers  jsonb := '[]'::jsonb;
  v_rec     record;
  v_band    text;
  v_worst   numeric := 0;
  v_worst_key text;
  v_est     numeric;
begin
  perform public.assert_admin();

  select coalesce(
           (select to_jsonb(s) from public.capacity_snapshots s
             order by captured_at desc limit 1),
           '{}'::jsonb)
    into v_latest;

  select jsonb_build_object(
           'db_size_min',  min(db_size_bytes),
           'db_size_max',  max(db_size_bytes),
           'connections_max', max(db_connections),
           'realtime_max', max(realtime_subscriptions),
           'rows', count(*)
         )
    into v_trend
    from public.capacity_snapshots
   where captured_at > now() - interval '24 hours';

  for v_rec in select * from public.capacity_layers_now() order by layer loop
    if v_rec.pct is null then
      v_band := 'unknown';
    elsif v_rec.pct < 50 then
      v_band := 'green';
    elsif v_rec.pct < 70 then
      v_band := 'yellow';
    elsif v_rec.pct < 85 then
      v_band := 'orange';
    else
      v_band := 'red';
    end if;

    v_layers := v_layers || jsonb_build_array(jsonb_build_object(
      'metric', v_rec.layer,
      'limit',  v_rec.limit_value,
      'pct',    v_rec.pct,
      'band',   v_band
    ));

    if v_rec.pct is not null and v_rec.pct > v_worst then
      v_worst := v_rec.pct;
      v_worst_key := v_rec.layer;
    end if;
  end loop;

  select min(round(limit_value / cost_per_user)) into v_est
    from public.capacity_config
   where cost_per_user is not null and cost_per_user > 0;

  return jsonb_build_object(
    'captured_at',    v_latest ->> 'captured_at',
    'layers',         v_layers,
    'limiting_layer', v_worst_key,
    'worst_pct',      v_worst,
    'band',           case
                        when v_worst = 0 then 'green'
                        when v_worst < 50 then 'green'
                        when v_worst < 70 then 'yellow'
                        when v_worst < 85 then 'orange'
                        else 'red'
                      end,
    'estimated_max_users', v_est,
    'trend_24h',      coalesce(v_trend, '{}'::jsonb),
    'latest',         case when v_latest = '{}'::jsonb then null else v_latest end
  );
end;
$$;

-- ----------------------------------------------------------------------------
-- 4) evaluate_capacity_alerts() — cron every 5 minutes.
-- ----------------------------------------------------------------------------
create or replace function public.evaluate_capacity_alerts()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cfg        jsonb;
  v_self       jsonb;
  v_cap        int;
  v_cooldown   interval;
  v_min_rank   int;
  v_layer      text;
  v_val        numeric;
  v_lim        numeric;
  v_pct        numeric;
  v_band       text;
  v_rank       int;
  v_self_level text;
  v_mult       numeric;
  v_daily      int;
  v_alert_id   bigint;
  v_project_ref text;
  v_secret     text;
  rank_of      constant jsonb := '{"green":0,"yellow":1,"orange":2,"red":3}'::jsonb;
begin
  select coalesce(value, '{}'::jsonb) into v_cfg
    from public.runtime_config where key = 'capacity_alert';
  v_cfg := coalesce(v_cfg, '{}'::jsonb);
  select coalesce(value, '{}'::jsonb) into v_self
    from public.runtime_config where key = 'self_heal';
  v_self := coalesce(v_self, '{}'::jsonb);

  v_cap      := coalesce((v_cfg ->> 'sms_per_day')::int, 20);
  v_cooldown := make_interval(mins => coalesce((v_cfg ->> 'cooldown_minutes')::int, 60));
  v_min_rank := coalesce((rank_of ->> coalesce(v_cfg ->> 'min_band', 'yellow'))::int, 1);

  select layer, current_value, limit_value, pct
    into v_layer, v_val, v_lim, v_pct
    from public.capacity_layers_now()
   where pct is not null
   order by pct desc
   limit 1;
  if v_pct is null then
    return;
  end if;

  v_band := case
              when v_pct >= 85 then 'red'
              when v_pct >= 70 then 'orange'
              when v_pct >= 50 then 'yellow'
              else 'green'
            end;
  v_rank := (rank_of ->> v_band)::int;

  -- (a) Self-heal level — inert unless the owner flips enabled to true.
  if coalesce((v_self ->> 'enabled')::boolean, false) then
    if v_rank >= 3 then
      v_self_level := 'emergency'; v_mult := 4;
    elsif v_rank = 2 then
      v_self_level := 'throttle';  v_mult := 2;
    elsif v_rank = 1 then
      v_self_level := 'watch';     v_mult := 1.5;
    else
      -- Recovery: only step down after 10 minutes without any sample >= 40 %.
      if exists (
           select 1 from public.capacity_snapshots s
             join public.capacity_config c on c.metric_key = 'db_size_bytes'
            where s.captured_at > now() - interval '10 minutes'
              and s.db_size_bytes is not null
              and 100.0 * s.db_size_bytes / c.limit_value >= 40
         ) or exists (
           select 1 from public.capacity_snapshots s
             join public.capacity_config c on c.metric_key = 'db_connections'
            where s.captured_at > now() - interval '10 minutes'
              and s.db_connections is not null
              and 100.0 * s.db_connections / c.limit_value >= 40
         ) then
        v_self_level := coalesce(v_self ->> 'level', 'none');
        v_mult := coalesce((v_self ->> 'poll_multiplier')::numeric, 1);
      else
        v_self_level := 'none';
        v_mult := 1;
      end if;
    end if;

    update public.runtime_config
       set value = value || jsonb_build_object(
             'level', v_self_level,
             'poll_multiplier', v_mult
           ),
           updated_at = now()
     where key = 'self_heal'
       and (value ->> 'level') is distinct from v_self_level;
  end if;

  -- (b) SMS decision.
  if v_rank < v_min_rank or v_rank < 1 then
    return;
  end if;

  if exists (
       select 1 from public.capacity_alerts
        where layer = v_layer and band = v_band
          and created_at > now() - v_cooldown
     ) then
    return;
  end if;

  select count(*) into v_daily
    from public.capacity_alerts
   where created_at >= ((now() at time zone 'Africa/Cairo')::date)::timestamp
                        at time zone 'Africa/Cairo';
  if v_daily >= v_cap then
    return;
  end if;

  insert into public.capacity_alerts (layer, band, value, limit_value, action, note)
  values (v_layer, v_band, v_val, v_lim, 'sms', 'queued')
  returning id into v_alert_id;

  select nullif(project_ref, ''), nullif(secret, '')
    into v_project_ref, v_secret
    from public.order_event_secret
   where id = 1;

  if v_project_ref is null or v_secret is null then
    update public.capacity_alerts set note = 'secret_not_configured' where id = v_alert_id;
    return;
  end if;

  perform net.http_post(
    url     := 'https://' || v_project_ref || '.supabase.co/functions/v1/send-capacity-alert',
    headers := jsonb_build_object(
      'Content-Type',         'application/json',
      'x-order-event-secret', v_secret
    ),
    body    := jsonb_build_object('alert_id', v_alert_id)
  );
end;
$$;

revoke all on function public.evaluate_capacity_alerts() from public, anon, authenticated;

select cron.unschedule('capacity-alert-evaluator')
 where exists (select 1 from cron.job where jobname = 'capacity-alert-evaluator');

select cron.schedule(
  'capacity-alert-evaluator',
  '*/5 * * * *',
  $$select public.evaluate_capacity_alerts();$$
);

-- ----------------------------------------------------------------------------
-- 5) get_runtime_levers() — the only client-facing lever read.
-- ----------------------------------------------------------------------------
create or replace function public.get_runtime_levers()
returns jsonb
language sql
security definer
set search_path = ''
stable
as $$
  select jsonb_build_object(
    'level',           coalesce((select value ->> 'level' from public.runtime_config where key = 'self_heal'), 'none'),
    'poll_multiplier', coalesce((select (value ->> 'poll_multiplier')::numeric from public.runtime_config where key = 'self_heal'), 1),
    'server_time',     now()
  );
$$;

comment on function public.get_runtime_levers() is
  'Client read of the self-heal level (poll_multiplier). No config secrets, no PII.';

revoke all on function public.get_runtime_levers() from public, anon;
grant execute on function public.get_runtime_levers() to authenticated, service_role;
