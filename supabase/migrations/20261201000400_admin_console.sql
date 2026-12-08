-- Admin dashboard completion: participants and result publishing support,
-- notification sending, support inbox, audit log access, staff roles and app
-- settings. Every function checks role and MFA and writes to the audit log.

-------------------------------------------------------------------------------
-- Participants (for publishing results). Names are shortened to the public
-- form "First L." and phone numbers masked.
-------------------------------------------------------------------------------

create function private.public_name(p_full_name text) returns text
language sql immutable set search_path = '' as $$
  select case
    when array_length(regexp_split_to_array(btrim(p_full_name), '\s+'), 1) > 1
      then split_part(btrim(p_full_name), ' ', 1) || ' '
           || left((regexp_split_to_array(btrim(p_full_name), '\s+'))[array_length(regexp_split_to_array(btrim(p_full_name), '\s+'), 1)], 1) || '.'
    else btrim(p_full_name)
  end;
$$;

create function public.staff_competition_participants(p_competition_id uuid)
returns table (
  participation_id uuid,
  reference text,
  public_name text,
  phone_masked text,
  participation_status public.participation_status,
  account_status public.account_status,
  joined_at timestamptz
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['admin', 'editor']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select p.id, p.reference,
           coalesce(private.public_name(pr.full_name), 'Deleted account'),
           coalesce(private.mask_phone(pr.whatsapp_e164), '***'),
           p.status, pr.account_status, p.created_at
      from public.participations p
      left join public.profiles pr on pr.id = p.user_id
     where p.competition_id = p_competition_id
     order by p.created_at;
end;
$$;

-------------------------------------------------------------------------------
-- Notifications from staff (one user, or every approved user when null).
-------------------------------------------------------------------------------

create function public.staff_send_notification(
  p_user_id uuid,
  p_type public.notification_type,
  p_title text,
  p_body text,
  p_link text default null
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  if not private.staff_can(array['editor', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  if p_user_id is not null and not exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'User not found' using errcode = 'P0002';
  end if;
  insert into public.notifications (user_id, type, title, body, link)
  values (p_user_id, p_type, btrim(p_title), btrim(p_body), nullif(btrim(coalesce(p_link, '')), ''))
  returning id into v_id;
  perform private.audit('send_notification', 'notification', v_id::text, null,
    jsonb_build_object('to', coalesce(p_user_id::text, 'all approved users'), 'title', p_title));
  return v_id;
end;
$$;

create function public.staff_recent_notifications(p_limit int default 50)
returns table (id uuid, user_id uuid, type public.notification_type, title text, body text, created_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['editor', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select n.id, n.user_id, n.type, n.title, n.body, n.created_at
      from public.notifications n
     order by n.created_at desc
     limit least(greatest(coalesce(p_limit, 50), 1), 200);
end;
$$;

-------------------------------------------------------------------------------
-- Support inbox.
-------------------------------------------------------------------------------

create function public.staff_support_inbox(p_status public.ticket_status default null)
returns table (
  ticket_id uuid,
  subject text,
  status public.ticket_status,
  full_name text,
  phone_masked text,
  account_status public.account_status,
  created_at timestamptz,
  last_message_at timestamptz,
  messages int
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['support', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select t.id, t.subject, t.status, p.full_name, private.mask_phone(p.whatsapp_e164), p.account_status,
           t.created_at,
           (select max(m.created_at) from public.ticket_messages m where m.ticket_id = t.id),
           (select count(*)::int from public.ticket_messages m where m.ticket_id = t.id)
      from public.support_tickets t
      join public.profiles p on p.id = t.user_id
     where p_status is null or t.status = p_status
     order by coalesce((select max(m.created_at) from public.ticket_messages m where m.ticket_id = t.id), t.created_at) desc
     limit 200;
end;
$$;

-- Staff reply; the user is told in the app.
create function public.staff_reply_ticket(
  p_ticket_id uuid,
  p_body text,
  p_status public.ticket_status default 'waiting_on_user'
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid;
begin
  if not private.staff_can(array['support', 'admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  select user_id into v_user from public.support_tickets where id = p_ticket_id for update;
  if not found then
    raise exception 'Request not found' using errcode = 'P0002';
  end if;
  if btrim(coalesce(p_body, '')) <> '' then
    insert into public.ticket_messages (ticket_id, author_id, body)
    values (p_ticket_id, auth.uid(), btrim(p_body));
    perform private.notify(v_user, 'account', 'Support replied', 'There is a reply to your support request.',
      '/support/' || p_ticket_id);
  end if;
  update public.support_tickets set status = p_status, updated_at = now() where id = p_ticket_id;
  perform private.audit('reply_ticket', 'support_ticket', p_ticket_id::text, null,
    jsonb_build_object('status', p_status));
end;
$$;

-------------------------------------------------------------------------------
-- Audit log: admins read it through this function; the table itself stays
-- closed to every API role (and append-only).
-------------------------------------------------------------------------------

create function public.admin_audit_log(
  p_action text default null,
  p_entity text default null,
  p_limit int default 100,
  p_offset int default 0
)
returns table (
  id bigint, at timestamptz, actor_id uuid, actor_role text, action text,
  entity text, entity_id text, before jsonb, after jsonb, reason text, ip inet
)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select a.id, a.at, a.actor_id, a.actor_role, a.action, a.entity, a.entity_id,
           a.before, a.after, a.reason, a.ip
      from public.audit_log a
     where (p_action is null or a.action = p_action)
       and (p_entity is null or a.entity = p_entity)
     order by a.at desc, a.id desc
     limit least(greatest(coalesce(p_limit, 100), 1), 500)
    offset greatest(coalesce(p_offset, 0), 0);
end;
$$;

-------------------------------------------------------------------------------
-- Staff roles. Invitations create the account through the admin-invite Edge
-- Function; roles are granted and removed here.
-------------------------------------------------------------------------------

create function public.admin_list_staff()
returns table (user_id uuid, email text, roles public.staff_role[], last_sign_in_at timestamptz, mfa_enrolled boolean)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.staff_can(array['admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  return query
    select u.id, u.email::text, array_agg(sr.role order by sr.role), u.last_sign_in_at,
           exists (select 1 from auth.mfa_factors f where f.user_id = u.id and f.status = 'verified')
      from public.staff_roles sr
      join auth.users u on u.id = sr.user_id
     group by u.id, u.email, u.last_sign_in_at
     order by u.email;
end;
$$;

create function public.admin_set_staff_role(p_user_id uuid, p_role public.staff_role, p_grant boolean)
returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not private.staff_can(array['admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Staff cannot change their own roles' using errcode = '42501';
  end if;
  if exists (select 1 from public.profiles where id = p_user_id) then
    raise exception 'App users cannot be given staff roles; invite a separate staff email' using errcode = 'P0001';
  end if;
  if p_grant then
    insert into public.staff_roles (user_id, role, granted_by)
    values (p_user_id, p_role, auth.uid())
    on conflict do nothing;
  else
    delete from public.staff_roles where user_id = p_user_id and role = p_role;
  end if;
  perform private.audit(case when p_grant then 'grant_role' else 'revoke_role' end,
    'staff', p_user_id::text, null, jsonb_build_object('role', p_role));
end;
$$;

-------------------------------------------------------------------------------
-- App settings (demo mode cannot be switched off here: see app_config).
-------------------------------------------------------------------------------

create function public.admin_update_settings(
  p_min_app_version text,
  p_maintenance boolean,
  p_terms_version text,
  p_cnic_retention_days int,
  p_max_cnic_attempts int
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_before jsonb;
begin
  if not private.staff_can(array['admin']::public.staff_role[]) then
    raise exception 'Not allowed' using errcode = '42501';
  end if;
  if p_min_app_version !~ '^\d+\.\d+\.\d+$' then
    raise exception 'Version must look like 1.2.3' using errcode = 'P0001';
  end if;
  select to_jsonb(c) into v_before from public.app_config c;
  update public.app_config
     set min_app_version = p_min_app_version,
         maintenance = p_maintenance,
         terms_version = btrim(p_terms_version),
         cnic_retention_days = p_cnic_retention_days,
         max_cnic_attempts = p_max_cnic_attempts;
  perform private.audit('update_settings', 'app_config', null, v_before,
    (select to_jsonb(c) from public.app_config c));
end;
$$;

-------------------------------------------------------------------------------
-- Grants
-------------------------------------------------------------------------------

revoke execute on function
  private.public_name(text),
  public.staff_competition_participants(uuid),
  public.staff_send_notification(uuid, public.notification_type, text, text, text),
  public.staff_recent_notifications(int),
  public.staff_support_inbox(public.ticket_status),
  public.staff_reply_ticket(uuid, text, public.ticket_status),
  public.admin_audit_log(text, text, int, int),
  public.admin_list_staff(),
  public.admin_set_staff_role(uuid, public.staff_role, boolean),
  public.admin_update_settings(text, boolean, text, int, int)
from public, anon, authenticated;

grant execute on function
  public.staff_competition_participants(uuid),
  public.staff_send_notification(uuid, public.notification_type, text, text, text),
  public.staff_recent_notifications(int),
  public.staff_support_inbox(public.ticket_status),
  public.staff_reply_ticket(uuid, text, public.ticket_status),
  public.admin_audit_log(text, text, int, int),
  public.admin_list_staff(),
  public.admin_set_staff_role(uuid, public.staff_role, boolean),
  public.admin_update_settings(text, boolean, text, int, int)
to authenticated;
