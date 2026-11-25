-- =============================================================================
-- Pseudo-email ↔ phone sync (root-cause fix for the "phone is taken" dead end)
--
-- Every account is keyed by a synthetic email `<phone>@mahwar.app`; GoTrue treats
-- it as the login identifier. When a user changed their phone, auth.users.email
-- kept the OLD synthetic address, so the abandoned number stayed permanently
-- "registered" at signup (422 user_already_exists) even though phone_in_use()
-- reported it free — a signup dead end with no way out from the UI.
-- (Confirmed in auth_logs on 2026-11-23 22:04 UTC: three repeated
--  POST /signup -> 422 user_already_exists for a number no profile owned.)
--
-- This BEFORE trigger rewrites the synthetic email to match the new phone, but
-- only when:
--   * the phone actually changed,
--   * the stored email is synthetic (`%@mahwar.app`) — real user emails are
--     never touched,
--   * the target synthetic email is not already owned by another account, so a
--     phone change can never fail with a 23505 unique violation.
--
-- profiles.email is synced downstream by the existing on_auth_user_email_updated
-- trigger; auth.identities.identity_data is synced here because identities.email
-- is a generated column over identity_data->>'email'.
-- =============================================================================

create or replace function public.sync_pseudo_email_from_phone()
returns trigger
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_digits    text;
  v_local     text;
  v_new_email text;
begin
  if new.phone is null or btrim(new.phone) = '' then
    return new;
  end if;

  -- Only synthetic identities are ours to rewrite; a real email is the user's.
  if new.email is null or lower(new.email) not like '%@mahwar.app' then
    return new;
  end if;

  v_digits := regexp_replace(new.phone, '\D', '', 'g');
  if length(v_digits) < 10 then
    return new;
  end if;

  -- Same canonical local form used by sync_phone_number_from_auth / profiles.phone_number.
  v_local     := '0' || right(v_digits, 10);
  v_new_email := v_local || '@mahwar.app';

  if lower(new.email) = v_new_email then
    return new;
  end if;

  -- Never collide with another account's synthetic email (would abort the phone change).
  if exists (
    select 1 from auth.users u
    where u.id <> new.id and lower(u.email) = v_new_email
  ) then
    return new;
  end if;

  new.email := v_new_email;
  new.raw_user_meta_data := jsonb_set(
    jsonb_set(coalesce(new.raw_user_meta_data, '{}'::jsonb), '{phone_number}', to_jsonb(v_local), true),
    '{email}', to_jsonb(v_new_email), true
  );

  update auth.identities
     set identity_data = jsonb_set(
           jsonb_set(identity_data, '{email}', to_jsonb(v_new_email), true),
           '{phone_number}', to_jsonb(v_local), true
         ),
         updated_at = now()
   where user_id = new.id
     and provider = 'email';

  return new;
end;
$function$;

drop trigger if exists on_auth_user_pseudo_email_synced on auth.users;
create trigger on_auth_user_pseudo_email_synced
  before update of phone, phone_confirmed_at on auth.users
  for each row
  when (new.phone is distinct from old.phone)
  execute function public.sync_pseudo_email_from_phone();
