-- Accounts: profiles, staff roles, identity (CNIC) submissions, document
-- access log, role helpers, audit helper and the auth.users triggers that
-- create profiles and record WhatsApp verification.

-------------------------------------------------------------------------------
-- Tables
-------------------------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  full_name text not null default '' check (char_length(full_name) <= 80),
  -- Path inside the private "avatars" bucket: "<user id>/<file>".
  avatar_path text check (avatar_path ~ '^[0-9a-f-]{36}/[A-Za-z0-9._-]{1,64}$'),
  -- Pakistani mobile numbers only.
  whatsapp_e164 text not null unique check (whatsapp_e164 ~ '^\+923[0-9]{9}$'),
  account_status public.account_status not null default 'incomplete',
  status_before_suspension public.account_status,
  phone_verified_at timestamptz,
  approved_at timestamptz,
  suspended_reason text check (char_length(suspended_reason) <= 500),
  accepted_terms_version text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index profiles_status_idx on public.profiles (account_status);

create table public.staff_roles (
  user_id uuid not null references auth.users (id) on delete cascade,
  role public.staff_role not null,
  granted_by uuid references auth.users (id) on delete set null,
  granted_at timestamptz not null default now(),
  primary key (user_id, role)
);

create table public.identity_submissions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  attempt_no int not null check (attempt_no between 1 and 10),
  -- HMAC-SHA256 of the CNIC number with a server-only key. Never plain text.
  cnic_hash text not null check (cnic_hash ~ '^[0-9a-f]{64}$'),
  cnic_last4 text not null check (cnic_last4 ~ '^[0-9]{4}$'),
  -- Paths in the private "identity-documents" bucket; null once purged.
  front_path text,
  back_path text,
  status public.cnic_review_status not null default 'pending',
  date_of_birth date,
  cnic_expiry date,
  reviewed_by uuid references auth.users (id) on delete set null,
  reviewed_at timestamptz,
  rejection_reason public.cnic_rejection_reason,
  rejection_note text check (char_length(rejection_note) <= 500),
  files_deleted_at timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, attempt_no),
  constraint rejection_has_reason check ((status = 'rejected') = (rejection_reason is not null)),
  constraint approval_has_details check (
    status <> 'approved'
    or (date_of_birth is not null and cnic_expiry is not null and reviewed_by is not null)
  ),
  constraint decision_is_stamped check ((status = 'pending') = (reviewed_at is null))
);
-- One approved account per CNIC; one open submission per user.
create unique index identity_submissions_one_approved_per_cnic
  on public.identity_submissions (cnic_hash) where status = 'approved';
create unique index identity_submissions_one_pending_per_user
  on public.identity_submissions (user_id) where status = 'pending';
create index identity_submissions_queue_idx
  on public.identity_submissions (created_at) where status = 'pending';

create table public.document_access_log (
  id bigint generated always as identity primary key,
  staff_id uuid not null references auth.users (id) on delete restrict,
  submission_id uuid not null references public.identity_submissions (id) on delete cascade,
  file text not null check (file in ('front', 'back')),
  viewed_at timestamptz not null default now(),
  ip inet
);

-------------------------------------------------------------------------------
-- Role helpers (used by RLS policies and functions)
-------------------------------------------------------------------------------

create function private.has_role(p_roles public.staff_role[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.staff_roles sr
    where sr.user_id = (select auth.uid()) and sr.role = any (p_roles)
  );
$$;

-- Staff access needs both the role and a TOTP-verified session (aal2).
create function private.staff_can(p_roles public.staff_role[]) returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce((select auth.jwt()) ->> 'aal', '') = 'aal2'
     and private.has_role(p_roles);
$$;

create function private.is_approved_user() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.account_status = 'approved'
  );
$$;

grant execute on function private.has_role(public.staff_role[]) to authenticated;
grant execute on function private.staff_can(public.staff_role[]) to authenticated;
grant execute on function private.is_approved_user() to authenticated;

-- Writes one audit row as the current caller (or "system" for cron jobs).
create function private.audit(
  p_action text,
  p_entity text,
  p_entity_id text,
  p_before jsonb default null,
  p_after jsonb default null,
  p_reason text default null
) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_actor uuid := auth.uid();
  v_role text;
begin
  if v_actor is null then
    v_role := 'system';
  else
    select coalesce(
      (select sr.role::text from public.staff_roles sr
        where sr.user_id = v_actor
        order by array_position(
          array['admin', 'verification_staff', 'editor', 'support']::text[], sr.role::text)
        limit 1),
      'user')
    into v_role;
  end if;

  insert into public.audit_log (actor_id, actor_role, action, entity, entity_id, before, after, reason, ip)
  values (v_actor, v_role, p_action, p_entity, p_entity_id, p_before, p_after, p_reason, private.request_ip());
end;
$$;

-------------------------------------------------------------------------------
-- Profile rules
-------------------------------------------------------------------------------

-- Moves a verified account to "approved" once every mandatory item is in
-- place: name, profile picture, accepted terms and a verified CNIC.
create function private.profiles_auto_approve() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.account_status = 'cnic_verified'
     and btrim(new.full_name) <> ''
     and new.avatar_path is not null
     and new.accepted_terms_version is not null then
    new.account_status := 'approved';
  end if;
  return new;
end;
$$;

-- Only valid status moves are possible, whoever makes the change.
create function private.profiles_guard() returns trigger
language plpgsql set search_path = '' as $$
declare
  v_old text := old.account_status::text;
  v_new text := new.account_status::text;
  v_allowed text[];
begin
  if v_new is distinct from v_old then
    v_allowed := case v_old
      when 'incomplete'    then array['otp_pending', 'otp_verified', 'suspended']
      when 'otp_pending'   then array['otp_verified', 'suspended']
      when 'otp_verified'  then array['cnic_pending', 'suspended']
      -- cnic_pending -> approved happens when review completes and every
      -- other mandatory item was already in place (auto-approve above).
      when 'cnic_pending'  then array['cnic_verified', 'cnic_rejected', 'approved', 'suspended']
      when 'cnic_rejected' then array['cnic_pending', 'suspended']
      when 'cnic_verified' then array['approved', 'suspended']
      when 'approved'      then array['suspended']
      when 'suspended'     then array[coalesce(old.status_before_suspension::text, '')]
    end;
    if not (v_new = any (v_allowed)) then
      raise exception 'Invalid account status change: % -> %', v_old, v_new
        using errcode = 'P0001';
    end if;
    if v_new = 'approved' then
      new.approved_at := now();
    end if;
  end if;

  -- The name is locked once the CNIC is under review or verified.
  if new.full_name is distinct from old.full_name
     and old.account_status in ('cnic_pending', 'cnic_verified', 'approved', 'suspended') then
    raise exception 'Name can no longer be changed' using errcode = 'P0001';
  end if;

  if new.whatsapp_e164 is distinct from old.whatsapp_e164
     and current_user not in ('postgres', 'supabase_admin', 'supabase_auth_admin', 'service_role') then
    raise exception 'WhatsApp number cannot be changed here' using errcode = '42501';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

-- Trigger names fire in alphabetical order: auto-approve, then guard.
create trigger profiles_a_auto_approve
  before update on public.profiles
  for each row execute function private.profiles_auto_approve();
create trigger profiles_b_guard
  before update on public.profiles
  for each row execute function private.profiles_guard();

-------------------------------------------------------------------------------
-- auth.users hooks
-------------------------------------------------------------------------------

-- Creates the profile when someone signs up with a phone number. Staff
-- accounts (email, by invitation) get no profile. Only Pakistani mobile
-- numbers can register, which also stops codes being sent abroad.
create function private.handle_new_auth_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_name text := left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), 80);
  v_status public.account_status;
begin
  if new.phone is null or new.phone = '' then
    return new;
  end if;
  if new.phone !~ '^923[0-9]{9}$' then
    raise exception 'Only Pakistani mobile numbers (+92 3XX XXXXXXX) can register'
      using errcode = 'P0001';
  end if;

  v_status := case
    when v_name = '' then 'incomplete'
    when new.phone_confirmed_at is not null then 'otp_verified'
    else 'otp_pending'
  end;

  insert into public.profiles (id, full_name, whatsapp_e164, account_status, phone_verified_at)
  values (new.id, v_name, '+' || new.phone, v_status, new.phone_confirmed_at);
  return new;
end;
$$;

-- Records a confirmed WhatsApp number. Supabase Auth sets phone_confirmed_at
-- only after it has verified the code itself; the app never checks codes.
create function private.handle_auth_user_update() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.phone is distinct from old.phone and new.phone is not null then
    if new.phone !~ '^923[0-9]{9}$' then
      raise exception 'Only Pakistani mobile numbers (+92 3XX XXXXXXX) can be used'
        using errcode = 'P0001';
    end if;
    update public.profiles set whatsapp_e164 = '+' || new.phone where id = new.id;
  end if;

  if old.phone_confirmed_at is null and new.phone_confirmed_at is not null then
    update public.profiles
       set phone_verified_at = new.phone_confirmed_at,
           account_status = case
             when account_status = 'otp_pending' then 'otp_verified'::public.account_status
             else account_status
           end
     where id = new.id;
    perform private.audit('phone_verified', 'profile', new.id::text);
  end if;
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_auth_user();
create trigger on_auth_user_updated
  after update of phone, phone_confirmed_at on auth.users
  for each row execute function private.handle_auth_user_update();

-------------------------------------------------------------------------------
-- RLS and grants
-------------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.staff_roles enable row level security;
alter table public.identity_submissions enable row level security;
alter table public.document_access_log enable row level security;

revoke all on public.profiles, public.staff_roles, public.identity_submissions,
  public.document_access_log from anon, authenticated;

-- profiles: users read their own row and may change only name and picture.
grant select on public.profiles to authenticated;
grant update (full_name, avatar_path) on public.profiles to authenticated;

create policy "profiles: read own" on public.profiles
  for select to authenticated using (id = (select auth.uid()));
create policy "profiles: staff read" on public.profiles
  for select to authenticated
  using (private.staff_can(array['support', 'verification_staff', 'admin']::public.staff_role[]));
create policy "profiles: update own" on public.profiles
  for update to authenticated
  using (id = (select auth.uid())) with check (id = (select auth.uid()));

-- staff_roles: staff can see their own roles; changes go through admin functions.
grant select on public.staff_roles to authenticated;
create policy "staff_roles: read own" on public.staff_roles
  for select to authenticated using (user_id = (select auth.uid()));
create policy "staff_roles: admin read" on public.staff_roles
  for select to authenticated using (private.staff_can(array['admin']::public.staff_role[]));

-- identity_submissions: users see only status and rejection reason of their
-- own submissions; never file paths, hash or dates. Inserts come from the
-- identity-upload Edge Function (service role) in Phase 3.
grant select (id, user_id, attempt_no, status, rejection_reason, rejection_note, created_at, reviewed_at)
  on public.identity_submissions to authenticated;
create policy "identity_submissions: read own" on public.identity_submissions
  for select to authenticated using (user_id = (select auth.uid()));

-- document_access_log: admins only (verification staff use identity-view).
create policy "document_access_log: admin read" on public.document_access_log
  for select to authenticated using (private.staff_can(array['admin']::public.staff_role[]));
