-- Foundation: enums, the private helper schema, safe default privileges,
-- app configuration and the append-only audit log.
--
-- Conventions for every later migration:
--   * RLS is enabled on every table in public.
--   * Supabase grants all privileges on new public objects to anon and
--     authenticated by default. We revoke that here for future objects and
--     grant only the exact columns and functions each role needs.
--   * Privileged work runs in SECURITY DEFINER functions with an empty
--     search_path and fully qualified names.

create extension if not exists pgcrypto with schema extensions;

-- Undo Supabase's per-schema defaults, so new tables are not exposed until
-- granted. (Postgres also lets PUBLIC execute every new function by global
-- default, which a per-schema rule cannot remove; each migration therefore
-- revokes function access explicitly, and 20261125000800_lockdown.sql
-- sweeps the private schema.)
alter default privileges in schema public revoke all on tables from anon, authenticated;
alter default privileges in schema public revoke all on sequences from anon, authenticated;
alter default privileges in schema public revoke execute on functions from anon, authenticated;

-- Helpers used inside RLS policies live here. The schema is not exposed by
-- the API; callers get USAGE so policies can call the granted helpers.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated, service_role;

-------------------------------------------------------------------------------
-- Enums
-------------------------------------------------------------------------------

create type public.account_status as enum (
  'incomplete', 'otp_pending', 'otp_verified', 'cnic_pending',
  'cnic_verified', 'cnic_rejected', 'approved', 'suspended'
);
create type public.cnic_review_status as enum ('pending', 'approved', 'rejected');
create type public.cnic_rejection_reason as enum (
  'blurry', 'mismatch', 'expired', 'duplicate', 'underage', 'other'
);
create type public.staff_role as enum ('support', 'verification_staff', 'editor', 'admin');
create type public.competition_status as enum (
  'draft', 'scheduled', 'open', 'closed', 'results_published', 'cancelled'
);
create type public.participation_status as enum ('active', 'withdrawn', 'disqualified');
create type public.ticket_status as enum ('open', 'waiting_on_user', 'resolved');
create type public.notification_type as enum ('verification', 'competition', 'result', 'account');

-------------------------------------------------------------------------------
-- App configuration (single row)
-------------------------------------------------------------------------------

create table public.app_config (
  id boolean primary key default true check (id),
  -- Demo-only until legal, provider and app store approval (Phase 8).
  -- The constraint makes turning it off a deliberate migration.
  demo_mode boolean not null default true constraint demo_mode_required check (demo_mode),
  min_app_version text not null default '1.0.0',
  maintenance boolean not null default false,
  terms_version text not null default '2026-11',
  min_age int not null default 18 check (min_age between 18 and 100),
  cnic_retention_days int not null default 30 check (cnic_retention_days between 1 and 3650),
  max_cnic_attempts int not null default 3 check (max_cnic_attempts between 1 and 10)
);
insert into public.app_config default values;

alter table public.app_config enable row level security;
revoke all on public.app_config from anon, authenticated;
grant select on public.app_config to anon, authenticated;
create policy "app_config is public" on public.app_config
  for select to anon, authenticated using (true);

-------------------------------------------------------------------------------
-- Audit log (append-only)
-------------------------------------------------------------------------------

create table public.audit_log (
  id bigint generated always as identity primary key,
  actor_id uuid,
  actor_role text not null,
  action text not null,
  entity text not null,
  entity_id text,
  before jsonb,
  after jsonb,
  reason text,
  ip inet,
  at timestamptz not null default now()
);
create index audit_log_entity_idx on public.audit_log (entity, entity_id);
create index audit_log_actor_idx on public.audit_log (actor_id, at desc);

alter table public.audit_log enable row level security;
revoke all on public.audit_log from anon, authenticated;

create function private.reject_audit_change() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'audit_log is append-only' using errcode = '42501';
end;
$$;

create trigger audit_log_append_only
  before update or delete on public.audit_log
  for each row execute function private.reject_audit_change();
create trigger audit_log_no_truncate
  before truncate on public.audit_log
  for each statement execute function private.reject_audit_change();

-- Caller IP from the API gateway headers, if any.
create function private.request_ip() returns inet
language plpgsql stable set search_path = '' as $$
declare
  v_raw text;
begin
  v_raw := split_part(
    coalesce(current_setting('request.headers', true), '{}')::json ->> 'x-forwarded-for',
    ',', 1
  );
  return nullif(btrim(v_raw), '')::inet;
exception when others then
  return null;
end;
$$;
