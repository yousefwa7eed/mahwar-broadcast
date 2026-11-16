-- Applied to the live project as migration version 20261116044153.
--
-- 20261116044120 revoked execute on the two new admin rating RPCs from
-- `authenticated` (copying the "admin tables are unreachable" instinct). That
-- was wrong: every existing admin_* RPC (admin_list_reports,
-- admin_reply_support_ticket, …) is granted to `authenticated` because
-- `assert_admin()` inside the function is the real guard — the dashboard calls
-- them through PostgREST with the admin's own JWT, so execute must be open to
-- that role. Restore the house pattern.

grant execute on function public.admin_list_rating_reviews(text, integer, integer) to authenticated;
grant execute on function public.admin_decide_rating(uuid, text, text) to authenticated;
