-- Staff console (admin dashboard) data access.
--
-- Staff read users and CNIC submissions only through these functions, which
-- check role and MFA and return masked phone numbers (proposal section 10:
-- "View user profiles (masked phone)"). The direct staff read policy on
-- profiles is removed so raw numbers are never selectable by staff.

drop policy "profiles: staff read" on public.profiles;

create function private.mask_phone(p_e164 text) returns text
language sql immutable set search_path = '' as $$
  select case when p_e164 ~ '^\+923[0-9]{9}$'
              then '+92 3** ***' || right(p_e164, 4)
              else '***' end;
$$;

-- Pending CNIC submissions, oldest first.
create function public.staff_identity_queue()
returns table (
  submission_id uuid,
  user_id uuid,
  full_name text,
  phone_masked text,
  attempt_no int,
  cnic_last4 text,
  submitted_at timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['verification_staff', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select s.id, s.user_id, p.full_name, private.mask_phone(p.whatsapp_e164),
           s.attempt_no, s.cnic_last4, s.created_at
      from public.identity_submissions s
      join public.profiles p on p.id = s.user_id
     where s.status = 'pending'
     order by s.created_at;
end;
$$;

-- One submission with what the reviewer needs to decide (no image paths:
-- images are opened through the identity-view function, which logs it).
create function public.staff_identity_submission(p_submission_id uuid)
returns table (
  submission_id uuid,
  user_id uuid,
  full_name text,
  phone_masked text,
  account_status public.account_status,
  attempt_no int,
  cnic_last4 text,
  status public.cnic_review_status,
  submitted_at timestamptz,
  reviewed_at timestamptz,
  rejection_reason public.cnic_rejection_reason,
  rejection_note text,
  files_available boolean,
  previous_attempts int
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['verification_staff', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select s.id, s.user_id, p.full_name, private.mask_phone(p.whatsapp_e164), p.account_status,
           s.attempt_no, s.cnic_last4, s.status, s.created_at, s.reviewed_at,
           s.rejection_reason, s.rejection_note,
           s.files_deleted_at is null and s.front_path is not null,
           (select count(*)::int from public.identity_submissions o
             where o.user_id = s.user_id and o.id <> s.id)
      from public.identity_submissions s
      join public.profiles p on p.id = s.user_id
     where s.id = p_submission_id;
end;
$$;

-- Users list for support, verification staff and admins. Searches by name
-- or by the last 4 digits of the number.
create function public.staff_list_users(
  p_search text default null,
  p_status public.account_status default null,
  p_limit int default 50,
  p_offset int default 0
)
returns table (
  id uuid,
  full_name text,
  phone_masked text,
  account_status public.account_status,
  created_at timestamptz,
  approved_at timestamptz,
  suspended_reason text
)
language plpgsql stable security definer set search_path = '' as $$
declare
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
begin
  if not private.staff_can(array['support', 'verification_staff', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select p.id, p.full_name, private.mask_phone(p.whatsapp_e164), p.account_status,
           p.created_at, p.approved_at, p.suspended_reason
      from public.profiles p
     where (p_status is null or p.account_status = p_status)
       and (v_search is null
            or p.full_name ilike '%' || v_search || '%'
            or (v_search ~ '^[0-9]{4}$' and right(p.whatsapp_e164, 4) = v_search))
     order by p.created_at desc
     limit least(greatest(coalesce(p_limit, 50), 1), 200)
    offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

-- The caller's staff roles (empty for app users). Used by the dashboard to
-- show only the modules a role may use.
create function public.staff_my_roles() returns public.staff_role[]
language sql stable security definer set search_path = '' as $$
  select coalesce(array_agg(sr.role order by sr.role), '{}')
    from public.staff_roles sr where sr.user_id = (select auth.uid());
$$;

-- Called by the identity-view Edge Function (service role) for every image
-- it opens, after it has checked the caller's role and MFA itself.
create function public.record_document_view(
  p_staff_id uuid,
  p_submission_id uuid,
  p_file text,
  p_ip text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_ip inet;
begin
  begin
    v_ip := nullif(p_ip, '')::inet;
  exception when others then
    v_ip := null;
  end;
  insert into public.document_access_log (staff_id, submission_id, file, ip)
  values (p_staff_id, p_submission_id, p_file, v_ip);
  insert into public.audit_log (actor_id, actor_role, action, entity, entity_id, after, ip)
  values (p_staff_id,
          coalesce((select sr.role::text from public.staff_roles sr where sr.user_id = p_staff_id
                    order by array_position(array['admin', 'verification_staff', 'editor', 'support']::text[], sr.role::text)
                    limit 1), 'unknown'),
          'view_identity_document', 'identity_submission', p_submission_id::text,
          jsonb_build_object('file', p_file), v_ip);
end;
$$;

revoke execute on function
  private.mask_phone(text),
  public.staff_identity_queue(),
  public.staff_identity_submission(uuid),
  public.staff_list_users(text, public.account_status, int, int),
  public.staff_my_roles(),
  public.record_document_view(uuid, uuid, text, text)
from public, anon, authenticated;

grant execute on function
  public.staff_identity_queue(),
  public.staff_identity_submission(uuid),
  public.staff_list_users(text, public.account_status, int, int),
  public.staff_my_roles()
to authenticated;

grant execute on function public.record_document_view(uuid, uuid, text, text) to service_role;
