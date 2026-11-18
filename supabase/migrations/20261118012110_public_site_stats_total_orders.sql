-- أرقام الموقع العام: إجمالي الطلبات + المكتملة + التقييمات + الخدمات
-- Adds `total_orders` so the public strip matches the admin dashboard's
-- "إجمالي الطلبات" headline instead of silently dropping the cancelled and
-- rejected test flows. Applied to the live project as 20261118012110.
--
-- Threat model:
--   * Aggregate counts only. No user ids, order ids, phones, names or
--     coordinates leave the database.
--   * total_orders counts every order row (all statuses); completed_orders
--     counts status = 'completed'.
--   * ratings_count counts only approved ratings; auto-flagged ones stay out
--     until an admin reviews them.
--   * SECURITY DEFINER with a fixed search_path so anon never gains table
--     access beyond these counters.

create or replace function public.public_site_stats()
returns jsonb
language sql
stable
security definer
set search_path = public
as $$
  select jsonb_build_object(
    'total_orders',     (select count(*) from public.orders),
    'completed_orders', (select count(*) from public.orders where status = 'completed'),
    'ratings_count',    (select count(*) from public.ratings where review_status = 'approved'),
    'services_count',   (select count(*) from public.service_types)
  );
$$;

revoke all on function public.public_site_stats() from public;
grant execute on function public.public_site_stats() to anon, authenticated;
