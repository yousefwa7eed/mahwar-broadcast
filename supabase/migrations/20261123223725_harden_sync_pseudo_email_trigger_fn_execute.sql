-- Trigger functions must not be callable over the REST API.
-- Match the ACL of the sibling auth triggers (handle_new_user,
-- handle_user_email_update): only postgres / service_role / the GoTrue role.
revoke all on function public.sync_pseudo_email_from_phone() from public, anon, authenticated;
grant execute on function public.sync_pseudo_email_from_phone() to supabase_auth_admin, service_role;
