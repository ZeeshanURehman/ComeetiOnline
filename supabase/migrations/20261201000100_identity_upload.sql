-- CNIC submission, called only by the identity-upload Edge Function
-- (service role) after it has validated and cleaned the images.
--
--   identity_submission_precheck(user, hash)   before the files are stored
--   record_identity_submission(...)            after the files are stored
--
-- Both run the same checks; the second one under a row lock, so two uploads
-- at once cannot both succeed.

alter table public.identity_submissions
  add column consent_version text check (char_length(consent_version) between 1 and 40);

-- Live profile updates for the app (status changes after staff review).
-- RLS still applies: a user receives only changes to their own row.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.profiles;
  end if;
end;
$$;

create function private.assert_can_submit_identity(p_user_id uuid, p_cnic_hash text)
returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_profile public.profiles;
  v_used int;
  v_max int := (select c.max_cnic_attempts from public.app_config c);
begin
  select * into v_profile from public.profiles where id = p_user_id for update;
  if not found then
    raise exception 'Account not found' using errcode = 'P0002';
  end if;
  if v_profile.phone_verified_at is null
     or v_profile.account_status not in ('otp_verified', 'cnic_rejected') then
    raise exception 'Your account is not ready for CNIC upload' using errcode = 'P0001';
  end if;
  if v_profile.accepted_terms_version is null or btrim(v_profile.full_name) = '' then
    raise exception 'Complete your details before uploading your CNIC' using errcode = 'P0001';
  end if;

  select count(*) into v_used from public.identity_submissions where user_id = p_user_id;
  if v_used >= v_max then
    raise exception 'You have used all CNIC upload attempts. Please contact support.'
      using errcode = 'P0001';
  end if;

  if p_cnic_hash !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid CNIC reference' using errcode = 'P0001';
  end if;
  if exists (select 1 from public.identity_submissions s
              where s.cnic_hash = p_cnic_hash and s.status = 'approved' and s.user_id <> p_user_id) then
    raise exception 'This CNIC is already registered to another account.' using errcode = '23505';
  end if;
  return v_used + 1;
end;
$$;

create function public.identity_submission_precheck(p_user_id uuid, p_cnic_hash text)
returns int
language sql security definer set search_path = '' as $$
  select private.assert_can_submit_identity(p_user_id, p_cnic_hash);
$$;

create function public.record_identity_submission(
  p_user_id uuid,
  p_submission_id uuid,
  p_cnic_hash text,
  p_cnic_last4 text,
  p_front_path text,
  p_back_path text,
  p_consent_version text
) returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_attempt int;
  v_prefix text := p_user_id::text || '/' || p_submission_id::text || '/';
begin
  v_attempt := private.assert_can_submit_identity(p_user_id, p_cnic_hash);

  if (p_front_path is distinct from v_prefix || 'front.jpg' and p_front_path is distinct from v_prefix || 'front.png')
     or (p_back_path is distinct from v_prefix || 'back.jpg' and p_back_path is distinct from v_prefix || 'back.png') then
    raise exception 'Unexpected file paths' using errcode = 'P0001';
  end if;
  if btrim(coalesce(p_consent_version, '')) = '' then
    raise exception 'Consent is required' using errcode = 'P0001';
  end if;

  insert into public.identity_submissions
    (id, user_id, attempt_no, cnic_hash, cnic_last4, front_path, back_path, consent_version)
  values
    (p_submission_id, p_user_id, v_attempt, p_cnic_hash, p_cnic_last4, p_front_path, p_back_path,
     p_consent_version);

  update public.profiles set account_status = 'cnic_pending' where id = p_user_id;

  insert into public.audit_log (actor_id, actor_role, action, entity, entity_id, after)
  values (p_user_id, 'user', 'submit_identity', 'identity_submission', p_submission_id::text,
          jsonb_build_object('attempt_no', v_attempt, 'consent_version', p_consent_version));

  perform private.notify(p_user_id, 'verification', 'CNIC received',
    'Our team will review your CNIC. We will let you know when it is done.', '/status');
  return v_attempt;
end;
$$;

revoke execute on function
  private.assert_can_submit_identity(uuid, text),
  public.identity_submission_precheck(uuid, text),
  public.record_identity_submission(uuid, uuid, text, text, text, text, text)
from public, anon, authenticated;

grant execute on function
  public.identity_submission_precheck(uuid, text),
  public.record_identity_submission(uuid, uuid, text, text, text, text, text)
to service_role;
