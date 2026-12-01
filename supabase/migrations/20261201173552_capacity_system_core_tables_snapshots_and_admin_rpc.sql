-- =============================================================================
-- Capacity system — Phase 3/4: config, snapshots, collector cron, admin RPC.
--
-- Scope: this is the "the system knows its own breaking point" core. It only
-- writes to its OWN tables (capacity_*) and reads system catalogs; it never
-- touches orders, money, closure or any user-facing flow.
--
-- Design rules kept in the same style as the rest of this repo:
--   * All four tables are admin-internal: RLS enabled + FORCE, zero policies,
--     every direct grant revoked from anon/authenticated. Reachable only
--     through SECURITY DEFINER functions (assert_admin() gate + aal2).
--   * Plan limits live in capacity_config (seeded from the Usage page), never
--     hardcoded in client code — the owner's live-data rule.
--   * The collector runs every minute, keeps 14 days, and is cheap: one INSERT
--     plus one bounded DELETE per run (bounded by the retention window).
-- =============================================================================

-- ----------------------------------------------------------------------------
-- 1) capacity_config — per-layer limit + headroom, seeded from the Free plan
-- ----------------------------------------------------------------------------
create table if not exists public.capacity_config (
  metric_key    text primary key,
  limit_value   numeric not null,
  unit          text not null,
  cost_per_user numeric,
  headroom_pct  int not null default 25 check (headroom_pct between 0 and 90),
  note          text,
  updated_at    timestamptz not null default now()
);

insert into public.capacity_config (metric_key, limit_value, unit, note) values
  ('db_size_bytes',          524288000,  'bytes',       'Free plan: 500 MB database size'),
  ('storage_bytes',          1073741824, 'bytes',       'Free plan: 1 GB file storage'),
  ('realtime_connections',   200,        'connections', 'Free plan: 200 concurrent realtime connections'),
  ('db_connections',         60,         'connections', 'server max_connections'),
  ('edge_invocations_month', 500000,     'invocations', 'Free plan: 500K edge invocations per month'),
  ('egress_bytes_month',     5368709120, 'bytes',       'Free plan: 5 GB egress per month')
on conflict (metric_key) do nothing;

-- ----------------------------------------------------------------------------
-- 2) capacity_snapshots — one numeric row per minute, 14-day retention
-- ----------------------------------------------------------------------------
create table if not exists public.capacity_snapshots (
  captured_at           timestamptz primary key default now(),
  db_size_bytes         bigint,
  cron_details_bytes    bigint,
  realtime_subscriptions int,
  realtime_users        int,
  db_connections        int,
  db_max_connections    int,
  active_queries        int,
  slow_queries          int
);

-- ----------------------------------------------------------------------------
-- 3) runtime_config — self-heal levers (used by later phases; inert until set)
-- ----------------------------------------------------------------------------
create table if not exists public.runtime_config (
  key        text primary key,
  value      jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

insert into public.runtime_config (key, value) values
  ('self_heal', '{"enabled": false, "level": "none"}')
on conflict (key) do nothing;

-- ----------------------------------------------------------------------------
-- 4) capacity_alerts — one row per alert decision (Phase 6 sends the SMS)
-- ----------------------------------------------------------------------------
create table if not exists public.capacity_alerts (
  id          bigserial primary key,
  created_at  timestamptz not null default now(),
  layer       text not null,
  band        text not null,
  value       numeric,
  limit_value numeric,
  action      text,
  sent        boolean not null default false,
  note        text
);

create index if not exists capacity_alerts_created_idx
  on public.capacity_alerts (created_at desc);

-- ----------------------------------------------------------------------------
-- 5) Hardening — default grants on new public tables include TRUNCATE etc.
--    RLS is enabled FORCE with zero policies and every direct grant revoked.
-- ----------------------------------------------------------------------------
alter table public.capacity_config    enable row level security;
alter table public.capacity_config    force  row level security;
alter table public.capacity_snapshots enable row level security;
alter table public.capacity_snapshots force  row level security;
alter table public.runtime_config     enable row level security;
alter table public.runtime_config     force  row level security;
alter table public.capacity_alerts    enable row level security;
alter table public.capacity_alerts    force  row level security;

revoke all on public.capacity_config    from anon, authenticated;
revoke all on public.capacity_snapshots from anon, authenticated;
revoke all on public.runtime_config     from anon, authenticated;
revoke all on public.capacity_alerts    from anon, authenticated;
revoke all on sequence public.capacity_alerts_id_seq from anon, authenticated;

-- ----------------------------------------------------------------------------
-- 6) Collector — one snapshot per minute + 14-day retention
-- ----------------------------------------------------------------------------
create or replace function public.collect_capacity_snapshot()
returns void
language plpgsql
security definer
set search_path = ''
as $$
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

  select count(*) filter (where state = 'active'),
         count(*) filter (where state = 'active'
                            and query_start < now() - interval '2 seconds'),
         count(*),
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
$$;

comment on function public.collect_capacity_snapshot() is
  'One capacity_snapshots row per minute + 14-day retention. Cron-only (capacity-snapshot-collector).';

revoke all on function public.collect_capacity_snapshot()
  from public, anon, authenticated;

select cron.unschedule('capacity-snapshot-collector')
 where exists (select 1 from cron.job where jobname = 'capacity-snapshot-collector');

select cron.schedule(
  'capacity-snapshot-collector',
  '* * * * *',
  $$select public.collect_capacity_snapshot();$$
);

-- ----------------------------------------------------------------------------
-- 7) admin_capacity_snapshot() — one jsonb payload for the dashboard gauge
--    Bands: green < 50 % of a layer's limit, yellow 50-70, orange 70-85,
--    red > 85. "limiting_layer" is the layer with the highest utilisation.
--    "estimated_max_users" stays null until k6 calibrates cost_per_user.
-- ----------------------------------------------------------------------------
create or replace function public.admin_capacity_snapshot()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_latest   jsonb := '{}'::jsonb;
  v_trend    jsonb;
  v_layers   jsonb := '[]'::jsonb;
  v_rec      record;
  v_pct      numeric;
  v_band     text;
  v_worst    numeric := 0;
  v_worst_key text;
  v_est      numeric;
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

  for v_rec in
    select c.metric_key, c.limit_value
      from public.capacity_config c
     order by c.metric_key
  loop
    v_pct := null;

    if v_rec.metric_key = 'db_size_bytes' and v_latest ? 'db_size_bytes' then
      v_pct := round(100.0 * (v_latest ->> 'db_size_bytes')::numeric / v_rec.limit_value, 2);
    elsif v_rec.metric_key = 'realtime_connections' and v_latest ? 'realtime_subscriptions' then
      v_pct := round(100.0 * (v_latest ->> 'realtime_subscriptions')::numeric / v_rec.limit_value, 2);
    elsif v_rec.metric_key = 'db_connections' and v_latest ? 'db_connections' then
      v_pct := round(100.0 * (v_latest ->> 'db_connections')::numeric / v_rec.limit_value, 2);
    end if;

    if v_pct is null then
      v_band := 'unknown';
    elsif v_pct < 50 then
      v_band := 'green';
    elsif v_pct < 70 then
      v_band := 'yellow';
    elsif v_pct < 85 then
      v_band := 'orange';
    else
      v_band := 'red';
    end if;

    v_layers := v_layers || jsonb_build_array(jsonb_build_object(
      'metric', v_rec.metric_key,
      'limit',  v_rec.limit_value,
      'pct',    v_pct,
      'band',   v_band
    ));

    if v_pct is not null and v_pct > v_worst then
      v_worst := v_pct;
      v_worst_key := v_rec.metric_key;
    end if;
  end loop;

  -- Worst case across layers that carry a calibrated per-user cost.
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

comment on function public.admin_capacity_snapshot() is
  'Admin dashboard gauge: per-layer utilisation, limiting layer, band and 24h trend. Guards: assert_admin (aal2).';

revoke all on function public.admin_capacity_snapshot() from public, anon;
grant execute on function public.admin_capacity_snapshot() to authenticated, service_role;
