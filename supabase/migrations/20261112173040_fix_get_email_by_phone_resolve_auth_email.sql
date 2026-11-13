-- =============================================================================
-- applied as: 20261112173040 | name: fix_get_email_by_phone_resolve_auth_email
-- verified against the live project 2026-11-12.
--
-- Phone sign-in was resolving the email from public.profiles (display data)
-- instead of auth.users. profiles.email can drift: the old profile screen wrote
-- the typed email into profiles BEFORE auth.updateUser accepted it (the Gmail
-- already belonged to another account, so GoTrue answered 422 email_exists while
-- profiles.email kept the new value). The phone then resolved to an email owned
-- by a DIFFERENT account -> GoTrue answers invalid_credentials forever and the
-- user can never sign in with a password.
-- Reported case: 01554775966 resolved to another account's Gmail.
--
-- The sign-in identifier is now read from auth.users (source of truth), matched
-- on the phone's national significant number so stored formats '+20', '0020',
-- '20xxxxxxxxxx' and local '0xxxxxxxxxx' all resolve. The per-phone throttle
-- (5 lookups / rolling hour) and the anon EXECUTE grant are unchanged: phone
-- login happens pre-auth, so revoking anon would lock every phone user out.
-- =============================================================================

create or replace function public.get_email_by_phone(p_phone text)
 returns text
 language plpgsql
 security definer
 set search_path = ''
as $function$
declare
  v_clean  text;
  v_digits text;
  v_email  text;
  v_recent int;
  v_limit  int := 5;  -- lookups per phone per rolling hour
begin
  v_clean := public.normalize_phone(p_phone);
  if v_clean is null or v_clean = '' then
    raise exception 'INVALID_PHONE';
  end if;

  -- opportunistic purge of stale attempts
  delete from public.email_lookup_attempts
   where attempted_at < now() - interval '1 day';

  select count(*)
    into v_recent
  from public.email_lookup_attempts
  where phone = v_clean
    and attempted_at > now() - interval '1 hour';

  if v_recent >= v_limit then
    raise exception 'TOO_MANY_LOOKUPS';
  end if;

  insert into public.email_lookup_attempts (phone)
  values (v_clean)
  returning id into v_recent;  -- reuse v_recent as scratch for row id

  -- National significant number with the country code: 01554775966 ->
  -- 201554775966 (same canonical form for +20 / 0020 / 20 / local inputs).
  v_digits := regexp_replace(v_clean, '\D', '', 'g');
  v_digits := case
    when left(v_digits, 4) = '0020' then substr(v_digits, 3)
    when left(v_digits, 2) = '20'   then v_digits
    when left(v_digits, 1) = '0'    then '20' || substr(v_digits, 2)
    else '20' || v_digits
  end;

  select u.email
    into v_email
  from auth.users u
  cross join lateral (
    select regexp_replace(coalesce(u.phone, ''), '\D', '', 'g') as d
  ) x
  where u.deleted_at is null
    and x.d <> ''
    and case
      when left(x.d, 4) = '0020' then substr(x.d, 3)
      when left(x.d, 2) = '20'   then x.d
      when left(x.d, 1) = '0'    then '20' || substr(x.d, 2)
      else '20' || x.d
    end = v_digits
  limit 1;

  if v_email is not null then
    update public.email_lookup_attempts
       set found = true
     where id = v_recent;
  end if;

  return v_email;
end;
$function$;

grant execute on function public.get_email_by_phone(text) to anon;
grant execute on function public.get_email_by_phone(text) to authenticated;
