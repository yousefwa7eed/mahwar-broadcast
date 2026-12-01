-- =============================================================================
-- Capacity Phase 1 — retention for cron.history + the two missing orders indexes
--
-- Evidence (2026-12-01 live audit):
--   * cron.job_run_details = 98 MB of a 122 MB database (80 %), unbounded since
--     2026-08-28 (515k rows, ~1 MB/day, plus 3 updates per run made by pg_cron).
--     On the Free 500 MB cap this is a scheduled outage in ~1 year.
--   * orders(car_owner_id, created_at DESC) missing -> owner history is a seq
--     scan + top-N sort.
--   * orders(respond_deadline) WHERE status='pending' missing -> the once-a-minute
--     pending sweep rides orders_single_pending_per_owner today (works, but the
--     predicate cannot be pushed down).
--
-- Privileges: cron.job_run_details is owned by supabase_admin; role postgres has
-- DELETE but not ownership, so no index can be created on it. The batched scan
-- is cheap at this size and after the first prune only ~60k rows remain.
--
-- Nothing here touches orders/money/closure semantics: retention is limited to
-- pg_cron's own run log; the two indexes are additive.
-- =============================================================================

create or replace function public.purge_cron_run_details(
  p_keep_days int default 7,
  p_batch     int default 25000
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted int;
  v_total   int := 0;
begin
  if p_keep_days < 1 or p_batch < 1 then
    raise exception 'BAD_ARGS: keep_days and batch must be >= 1';
  end if;

  loop
    delete from cron.job_run_details
     where runid in (
       select runid
         from cron.job_run_details
        where start_time < now() - make_interval(days => p_keep_days)
        limit p_batch
     );
    get diagnostics v_deleted = row_count;
    v_total := v_total + v_deleted;
    exit when v_deleted = 0;
  end loop;

  return v_total;
end;
$$;

comment on function public.purge_cron_run_details(int, int) is
  'Prunes cron.job_run_details older than p_keep_days (default 7). Scheduled hourly by pg_cron; Free-plan capacity guard.';

revoke all on function public.purge_cron_run_details(int, int)
  from public, anon, authenticated;

-- Idempotent scheduling.
select cron.unschedule('purge-cron-run-details')
 where exists (select 1 from cron.job where jobname = 'purge-cron-run-details');

select cron.schedule(
  'purge-cron-run-details',
  '7 * * * *',
  $$select public.purge_cron_run_details();$$
);

-- The two indexes the audit confirmed missing.
create index if not exists orders_owner_history_idx
  on public.orders (car_owner_id, created_at desc);

create index if not exists orders_pending_deadline_idx
  on public.orders (respond_deadline)
  where status = 'pending';
