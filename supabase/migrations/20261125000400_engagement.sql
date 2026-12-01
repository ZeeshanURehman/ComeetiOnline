-- Notifications and support tickets.

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  -- null = every approved user (broadcast).
  user_id uuid references public.profiles (id) on delete cascade,
  type public.notification_type not null,
  title text not null check (char_length(title) between 1 and 120),
  body text not null check (char_length(body) between 1 and 1000),
  -- In-app route, e.g. "/competitions/<id>".
  link text check (link ~ '^/[A-Za-z0-9/_-]*$'),
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

-- Read state of broadcast notifications, per user.
create table public.notification_reads (
  notification_id uuid not null references public.notifications (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  read_at timestamptz not null default now(),
  primary key (notification_id, user_id)
);

create table public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade default auth.uid(),
  subject text not null check (char_length(subject) between 3 and 120),
  status public.ticket_status not null default 'open',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index support_tickets_user_idx on public.support_tickets (user_id, created_at desc);
create index support_tickets_open_idx on public.support_tickets (created_at) where status <> 'resolved';

create table public.ticket_messages (
  id uuid primary key default gen_random_uuid(),
  ticket_id uuid not null references public.support_tickets (id) on delete cascade,
  author_id uuid references auth.users (id) on delete set null default auth.uid(),
  body text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default now()
);
create index ticket_messages_ticket_idx on public.ticket_messages (ticket_id, created_at);

create function private.notify(
  p_user_id uuid,
  p_type public.notification_type,
  p_title text,
  p_body text,
  p_link text default null
) returns void
language sql security definer set search_path = '' as $$
  insert into public.notifications (user_id, type, title, body, link)
  values (p_user_id, p_type, p_title, p_body, p_link);
$$;

create function private.is_ticket_owner(p_ticket_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.support_tickets t
    where t.id = p_ticket_id and t.user_id = (select auth.uid())
  );
$$;
grant execute on function private.is_ticket_owner(uuid) to authenticated;

-------------------------------------------------------------------------------
-- RLS and grants
-------------------------------------------------------------------------------

alter table public.notifications enable row level security;
alter table public.notification_reads enable row level security;
alter table public.support_tickets enable row level security;
alter table public.ticket_messages enable row level security;

revoke all on public.notifications, public.notification_reads, public.support_tickets,
  public.ticket_messages from anon, authenticated;

-- notifications: own rows and broadcasts (approved users). Read state is set
-- through mark_notifications_read(). Sending is a staff function (Phase 6).
grant select on public.notifications, public.notification_reads to authenticated;
create policy "notifications: read own and broadcast" on public.notifications
  for select to authenticated
  using (user_id = (select auth.uid()) or (user_id is null and private.is_approved_user()));
create policy "notification_reads: read own" on public.notification_reads
  for select to authenticated using (user_id = (select auth.uid()));

-- support tickets: users create and read their own; support and admin
-- read all, reply, and change status.
grant select on public.support_tickets, public.ticket_messages to authenticated;
grant insert (subject) on public.support_tickets to authenticated;
grant update (status) on public.support_tickets to authenticated;
grant insert (ticket_id, body) on public.ticket_messages to authenticated;

create policy "support_tickets: read own" on public.support_tickets
  for select to authenticated using (user_id = (select auth.uid()));
create policy "support_tickets: create own" on public.support_tickets
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "support_tickets: staff read" on public.support_tickets
  for select to authenticated
  using (private.staff_can(array['support', 'admin']::public.staff_role[]));
create policy "support_tickets: staff update" on public.support_tickets
  for update to authenticated
  using (private.staff_can(array['support', 'admin']::public.staff_role[]))
  with check (private.staff_can(array['support', 'admin']::public.staff_role[]));

create policy "ticket_messages: read own tickets" on public.ticket_messages
  for select to authenticated using (private.is_ticket_owner(ticket_id));
create policy "ticket_messages: write on own open tickets" on public.ticket_messages
  for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and private.is_ticket_owner(ticket_id)
    and exists (select 1 from public.support_tickets t
                where t.id = ticket_id and t.status <> 'resolved')
  );
create policy "ticket_messages: staff read" on public.ticket_messages
  for select to authenticated
  using (private.staff_can(array['support', 'admin']::public.staff_role[]));
create policy "ticket_messages: staff write" on public.ticket_messages
  for insert to authenticated
  with check (
    author_id = (select auth.uid())
    and private.staff_can(array['support', 'admin']::public.staff_role[])
  );
