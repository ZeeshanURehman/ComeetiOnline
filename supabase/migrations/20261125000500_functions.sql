-- Server-side functions. Every rule that matters is enforced here or in
-- table constraints, so a modified app cannot get around it.
--
-- Error codes: 42501 = not allowed, P0001 = rule not met, P0002 = not found,
-- 23505 = duplicate.

-------------------------------------------------------------------------------
-- Users
-------------------------------------------------------------------------------

-- Registration step 1: name and accepted terms.
create function public.submit_basic_details(p_full_name text, p_terms_version text)
returns public.account_status
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_name text := btrim(coalesce(p_full_name, ''));
  v_profile public.profiles;
  v_status public.account_status;
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  if char_length(v_name) < 3 or char_length(v_name) > 80 or v_name ~ '[0-9@]' then
    raise exception 'Enter your full name as on your CNIC' using errcode = 'P0001';
  end if;
  if p_terms_version is distinct from (select c.terms_version from public.app_config c) then
    raise exception 'Please accept the current terms' using errcode = 'P0001';
  end if;

  select * into v_profile from public.profiles where id = v_uid for update;
  if not found then
    raise exception 'Profile not found' using errcode = 'P0002';
  end if;
  if v_profile.account_status not in ('incomplete', 'otp_pending', 'otp_verified', 'cnic_rejected') then
    raise exception 'Details can no longer be changed' using errcode = 'P0001';
  end if;

  v_status := case
    when v_profile.account_status <> 'incomplete' then v_profile.account_status
    when v_profile.phone_verified_at is not null then 'otp_verified'
    else 'otp_pending'
  end;

  update public.profiles
     set full_name = v_name,
         accepted_terms_version = p_terms_version,
         account_status = v_status
   where id = v_uid;
  return v_status;
end;
$$;

-- Marks notifications read: the given ids, or all when null.
create function public.mark_notifications_read(p_ids uuid[] default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;

  update public.notifications
     set read_at = now()
   where user_id = v_uid and read_at is null
     and (p_ids is null or id = any (p_ids));

  if private.is_approved_user() then
    insert into public.notification_reads (notification_id, user_id)
    select n.id, v_uid from public.notifications n
     where n.user_id is null and (p_ids is null or n.id = any (p_ids))
    on conflict do nothing;
  end if;
end;
$$;

-- Joins a competition. Free; no money is involved anywhere.
create function public.participate(p_competition_id uuid)
returns text
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_status public.account_status;
  v_comp public.competitions;
  v_rules public.competition_rules;
  v_min_age int;
  v_dob date;
  v_count int;
  v_ref text;
begin
  if v_uid is null then
    raise exception 'Not signed in' using errcode = '42501';
  end if;
  select p.account_status into v_status from public.profiles p where p.id = v_uid;
  if v_status is distinct from 'approved' then
    raise exception 'Your account is not approved' using errcode = '42501';
  end if;

  -- Row lock: participation cap and duplicates are checked one at a time.
  select * into v_comp from public.competitions where id = p_competition_id for update;
  if not found or v_comp.status = 'draft' then
    raise exception 'Competition not found' using errcode = 'P0002';
  end if;
  if v_comp.status <> 'open' or now() < v_comp.opens_at or now() >= v_comp.closes_at then
    raise exception 'This competition is not open' using errcode = 'P0001';
  end if;

  select * into v_rules from public.competition_rules
   where id = v_comp.rules_id and published_at is not null;
  if not found then
    raise exception 'This competition is not open' using errcode = 'P0001';
  end if;

  if exists (select 1 from public.participations
              where competition_id = v_comp.id and user_id = v_uid) then
    raise exception 'You are already participating' using errcode = '23505';
  end if;

  v_min_age := greatest(
    coalesce((v_rules.eligibility ->> 'min_age')::int, 0),
    (select c.min_age from public.app_config c)
  );
  select s.date_of_birth into v_dob from public.identity_submissions s
   where s.user_id = v_uid and s.status = 'approved'
   order by s.reviewed_at desc limit 1;
  if v_dob is null or age(current_date, v_dob) < make_interval(years => v_min_age) then
    raise exception 'You do not meet the eligibility rules' using errcode = 'P0001';
  end if;

  if v_comp.max_participants is not null then
    select count(*) into v_count from public.participations
     where competition_id = v_comp.id and status = 'active';
    if v_count >= v_comp.max_participants then
      raise exception 'This competition is full' using errcode = 'P0001';
    end if;
  end if;

  for v_attempt in 1..5 loop
    v_ref := private.new_reference();
    begin
      insert into public.participations (reference, competition_id, user_id, rules_id)
      values (v_ref, v_comp.id, v_uid, v_rules.id);
      exit;
    exception when unique_violation then
      -- Reference clash (about 1 in a trillion): try another one.
      v_ref := null;
    end;
  end loop;
  if v_ref is null then
    raise exception 'Could not create a reference; please try again' using errcode = 'P0001';
  end if;

  perform private.audit('participate', 'competition', v_comp.id::text, null,
    jsonb_build_object('reference', v_ref, 'rules_id', v_rules.id));
  return v_ref;
end;
$$;

-------------------------------------------------------------------------------
-- Staff (all require the role and an MFA-verified session)
-------------------------------------------------------------------------------

create function public.review_identity(
  p_submission_id uuid,
  p_decision public.cnic_review_status,
  p_reason public.cnic_rejection_reason default null,
  p_note text default null,
  p_date_of_birth date default null,
  p_cnic_expiry date default null
) returns public.account_status
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  v_sub public.identity_submissions;
  v_status public.account_status;
  v_min_age int := (select c.min_age from public.app_config c);
begin
  if not private.staff_can(array['verification_staff', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;

  select * into v_sub from public.identity_submissions where id = p_submission_id for update;
  if not found then
    raise exception 'Submission not found' using errcode = 'P0002';
  end if;
  if v_sub.user_id = v_uid then
    raise exception 'Staff cannot review their own submission' using errcode = '42501';
  end if;
  if v_sub.status <> 'pending' then
    raise exception 'This submission has already been reviewed' using errcode = 'P0001';
  end if;

  if p_decision = 'approved' then
    if p_date_of_birth is null or p_cnic_expiry is null then
      raise exception 'Enter the date of birth and expiry from the CNIC' using errcode = 'P0001';
    end if;
    if p_cnic_expiry < current_date then
      raise exception 'The CNIC has expired; reject it as expired' using errcode = 'P0001';
    end if;
    if age(current_date, p_date_of_birth) < make_interval(years => v_min_age) then
      raise exception 'Below the minimum age; reject it as underage' using errcode = 'P0001';
    end if;
    if exists (select 1 from public.identity_submissions s
                where s.cnic_hash = v_sub.cnic_hash and s.status = 'approved') then
      raise exception 'This CNIC is already verified on another account; reject it as duplicate'
        using errcode = '23505';
    end if;

    update public.identity_submissions
       set status = 'approved', date_of_birth = p_date_of_birth, cnic_expiry = p_cnic_expiry,
           reviewed_by = v_uid, reviewed_at = now()
     where id = v_sub.id;
    update public.profiles set account_status = 'cnic_verified'
     where id = v_sub.user_id
    returning account_status into v_status;

    if v_status = 'approved' then
      perform private.notify(v_sub.user_id, 'account', 'Your account is approved',
        'Your identity is verified. You can now take part in competitions.', '/home');
    else
      perform private.notify(v_sub.user_id, 'verification', 'CNIC verified',
        'Your CNIC is verified. Complete your profile to finish setting up your account.', '/profile');
    end if;

  elsif p_decision = 'rejected' then
    if p_reason is null then
      raise exception 'Choose a rejection reason' using errcode = 'P0001';
    end if;
    update public.identity_submissions
       set status = 'rejected', rejection_reason = p_reason,
           rejection_note = nullif(btrim(coalesce(p_note, '')), ''),
           reviewed_by = v_uid, reviewed_at = now()
     where id = v_sub.id;
    update public.profiles set account_status = 'cnic_rejected'
     where id = v_sub.user_id
    returning account_status into v_status;
    perform private.notify(v_sub.user_id, 'verification', 'We could not verify your CNIC',
      'Please upload clear photos of your CNIC again.', '/status');

  else
    raise exception 'Decision must be approved or rejected' using errcode = 'P0001';
  end if;

  perform private.audit('review_identity', 'identity_submission', v_sub.id::text,
    jsonb_build_object('status', v_sub.status),
    jsonb_build_object('status', p_decision, 'reason', p_reason),
    p_note);
  return v_status;
end;
$$;

create function public.set_competition_status(
  p_competition_id uuid,
  p_status public.competition_status
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_old public.competition_status;
begin
  if not private.staff_can(array['editor', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  if p_status = 'results_published' then
    raise exception 'Use publish_result to publish results' using errcode = 'P0001';
  end if;

  select status into v_old from public.competitions where id = p_competition_id for update;
  if not found then
    raise exception 'Competition not found' using errcode = 'P0002';
  end if;

  -- Transition rules live in the competitions_guard trigger.
  update public.competitions set status = p_status where id = p_competition_id;

  perform private.audit('set_competition_status', 'competition', p_competition_id::text,
    jsonb_build_object('status', v_old), jsonb_build_object('status', p_status));
end;
$$;

-- Publishes the result of a closed competition. Winners are chosen by the
-- admin and must be active participants; nothing is selected automatically.
-- p_winners: [{"participation_id": uuid, "display_name": "Ali K.", "city": "Lahore", "position": 1}]
create function public.publish_result(
  p_competition_id uuid,
  p_summary text,
  p_winners jsonb
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_comp public.competitions;
  v_demo boolean := (select c.demo_mode from public.app_config c);
  v_winner jsonb;
  v_participation public.participations;
begin
  if not private.staff_can(array['admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;

  select * into v_comp from public.competitions where id = p_competition_id for update;
  if not found then
    raise exception 'Competition not found' using errcode = 'P0002';
  end if;
  if v_comp.status <> 'closed' then
    raise exception 'Results can only be published for a closed competition' using errcode = 'P0001';
  end if;
  if jsonb_typeof(p_winners) is distinct from 'array' or jsonb_array_length(p_winners) = 0 then
    raise exception 'Add at least one winner' using errcode = 'P0001';
  end if;

  insert into public.results (competition_id, summary, is_demo, published_by)
  values (v_comp.id, coalesce(p_summary, ''), v_demo or v_comp.is_demo, auth.uid());

  for v_winner in select * from jsonb_array_elements(p_winners) loop
    select * into v_participation from public.participations
     where id = (v_winner ->> 'participation_id')::uuid;
    if not found or v_participation.competition_id <> v_comp.id
       or v_participation.status <> 'active' or v_participation.user_id is null then
      raise exception 'Winners must be active participants of this competition'
        using errcode = 'P0001';
    end if;
    insert into public.winners (competition_id, participation_id, display_name, city, position, is_demo)
    values (v_comp.id, v_participation.id, btrim(v_winner ->> 'display_name'),
            btrim(v_winner ->> 'city'), (v_winner ->> 'position')::int, v_demo or v_comp.is_demo);
  end loop;

  update public.competitions set status = 'results_published' where id = v_comp.id;

  insert into public.notifications (user_id, type, title, body, link)
  select p.user_id, 'result', 'Result published', 'The result of "' || v_comp.title || '" is out.', '/results'
    from public.participations p
   where p.competition_id = v_comp.id and p.user_id is not null;

  perform private.audit('publish_result', 'competition', v_comp.id::text, null,
    jsonb_build_object('winners', p_winners, 'is_demo', v_demo or v_comp.is_demo));
end;
$$;

create function public.set_account_suspension(
  p_user_id uuid,
  p_suspended boolean,
  p_reason text
) returns public.account_status
language plpgsql security definer set search_path = '' as $$
declare
  v_profile public.profiles;
  v_status public.account_status;
begin
  if not private.staff_can(array['admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Staff cannot change their own account status' using errcode = '42501';
  end if;
  if btrim(coalesce(p_reason, '')) = '' then
    raise exception 'Give a reason' using errcode = 'P0001';
  end if;

  select * into v_profile from public.profiles where id = p_user_id for update;
  if not found then
    raise exception 'Account not found' using errcode = 'P0002';
  end if;

  if p_suspended then
    if v_profile.account_status = 'suspended' then
      return v_profile.account_status;
    end if;
    update public.profiles
       set status_before_suspension = account_status,
           account_status = 'suspended',
           suspended_reason = btrim(p_reason)
     where id = p_user_id
    returning account_status into v_status;
    perform private.notify(p_user_id, 'account', 'Account suspended',
      'Your account is suspended. Contact support for help.', '/status');
  else
    if v_profile.account_status <> 'suspended' then
      return v_profile.account_status;
    end if;
    update public.profiles
       set account_status = status_before_suspension,
           status_before_suspension = null,
           suspended_reason = null
     where id = p_user_id
    returning account_status into v_status;
    perform private.notify(p_user_id, 'account', 'Account restored',
      'Your account is active again.', '/home');
  end if;

  perform private.audit(case when p_suspended then 'suspend' else 'unsuspend' end,
    'profile', p_user_id::text,
    jsonb_build_object('status', v_profile.account_status),
    jsonb_build_object('status', v_status), p_reason);
  return v_status;
end;
$$;

-------------------------------------------------------------------------------
-- Grants
-------------------------------------------------------------------------------

revoke execute on function
  public.submit_basic_details(text, text),
  public.mark_notifications_read(uuid[]),
  public.participate(uuid),
  public.review_identity(uuid, public.cnic_review_status, public.cnic_rejection_reason, text, date, date),
  public.set_competition_status(uuid, public.competition_status),
  public.publish_result(uuid, text, jsonb),
  public.set_account_suspension(uuid, boolean, text)
from public, anon;

grant execute on function
  public.submit_basic_details(text, text),
  public.mark_notifications_read(uuid[]),
  public.participate(uuid),
  public.review_identity(uuid, public.cnic_review_status, public.cnic_rejection_reason, text, date, date),
  public.set_competition_status(uuid, public.competition_status),
  public.publish_result(uuid, text, jsonb),
  public.set_account_suspension(uuid, boolean, text)
to authenticated;
