-- Competitions, images, rules, participations, results and winners, plus
-- the competition_feed view the app reads.
--
-- There is no money field anywhere: no entry fee, no balance, no transfer.
-- Participation is free and recorded only through participate().
-- Winners are named by an admin through publish_result(); nothing here
-- selects winners automatically or at random.

create table public.competitions (
  id uuid primary key default gen_random_uuid(),
  title text not null check (char_length(title) between 3 and 120),
  prize_title text not null check (char_length(prize_title) between 2 and 120),
  description text not null default '' check (char_length(description) <= 5000),
  prize_value_pkr bigint not null check (prize_value_pkr > 0),
  opens_at timestamptz not null,
  closes_at timestamptz not null,
  status public.competition_status not null default 'draft',
  featured_rank int check (featured_rank between 1 and 5),
  max_participants int check (max_participants > 0),
  rules_id uuid,
  -- Always true while app_config.demo_mode is on (see guard trigger).
  is_demo boolean not null default true,
  closing_notice_sent_at timestamptz,
  created_by uuid references auth.users (id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint closes_after_opens check (closes_at > opens_at)
);
create index competitions_status_idx on public.competitions (status, opens_at);
create unique index competitions_featured_rank_idx
  on public.competitions (featured_rank)
  where featured_rank is not null and status in ('scheduled', 'open');

create table public.competition_images (
  id uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions (id) on delete cascade,
  -- Path in the public "prize-images" bucket.
  path text not null check (char_length(path) between 3 and 300),
  alt_text text not null check (char_length(alt_text) between 3 and 200),
  sort_order int not null default 0
);
create index competition_images_competition_idx on public.competition_images (competition_id, sort_order);

create table public.competition_rules (
  id uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.competitions (id) on delete cascade,
  version int not null check (version > 0),
  eligibility jsonb not null default '{"min_age": 18, "verification_required": true}'
    check (jsonb_typeof(eligibility) = 'object'),
  rules_text text not null check (char_length(rules_text) between 10 and 20000),
  published_at timestamptz,
  created_at timestamptz not null default now(),
  unique (competition_id, version)
);

alter table public.competitions
  add constraint competitions_rules_fk foreign key (rules_id)
  references public.competition_rules (id) on delete restrict;

create table public.participations (
  id uuid primary key default gen_random_uuid(),
  reference text not null unique check (reference ~ '^CO-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$'),
  competition_id uuid not null references public.competitions (id) on delete restrict,
  -- Set to null when an account is deleted; the anonymised row stays for audit.
  user_id uuid references public.profiles (id) on delete set null,
  rules_id uuid not null references public.competition_rules (id) on delete restrict,
  status public.participation_status not null default 'active',
  created_at timestamptz not null default now(),
  unique (competition_id, user_id)
);
create index participations_user_idx on public.participations (user_id, created_at desc);

create table public.results (
  competition_id uuid primary key references public.competitions (id) on delete restrict,
  announced_at timestamptz not null default now(),
  summary text not null default '' check (char_length(summary) <= 2000),
  is_demo boolean not null default true,
  published_by uuid references auth.users (id) on delete set null
);

create table public.winners (
  id uuid primary key default gen_random_uuid(),
  competition_id uuid not null references public.results (competition_id) on delete restrict,
  participation_id uuid not null unique references public.participations (id) on delete restrict,
  -- First name and last initial only, e.g. "Ali K." Never phone or CNIC.
  display_name text not null check (display_name ~ '^[^0-9@+]{2,40}$'),
  city text not null check (city ~ '^[^0-9@+]{2,60}$'),
  position int not null check (position > 0),
  is_demo boolean not null default true,
  unique (competition_id, position)
);

-------------------------------------------------------------------------------
-- Guards
-------------------------------------------------------------------------------

create function private.competitions_guard() returns trigger
language plpgsql set search_path = '' as $$
declare
  v_old text := case when tg_op = 'UPDATE' then old.status::text end;
  v_new text := new.status::text;
  v_allowed text[];
begin
  if tg_op = 'INSERT' then
    if new.status <> 'draft' then
      raise exception 'New competitions start as draft' using errcode = 'P0001';
    end if;
  elsif v_new is distinct from v_old then
    v_allowed := case v_old
      when 'draft'     then array['scheduled', 'cancelled']
      when 'scheduled' then array['draft', 'open', 'cancelled']
      when 'open'      then array['closed', 'cancelled']
      when 'closed'    then array['results_published', 'cancelled']
      else array[]::text[]
    end;
    if not (v_new = any (v_allowed)) then
      raise exception 'Invalid competition status change: % -> %', v_old, v_new
        using errcode = 'P0001';
    end if;
    if v_new in ('scheduled', 'open') and not exists (
      select 1 from public.competition_rules r
      where r.id = new.rules_id and r.competition_id = new.id and r.published_at is not null
    ) then
      raise exception 'Publish the competition rules first' using errcode = 'P0001';
    end if;
  end if;

  -- Prize details are frozen once a competition opens.
  if tg_op = 'UPDATE' and old.status not in ('draft', 'scheduled') and (
       new.title, new.prize_title, new.description, new.prize_value_pkr,
       new.opens_at, new.closes_at, new.max_participants, new.rules_id
     ) is distinct from (
       old.title, old.prize_title, old.description, old.prize_value_pkr,
       old.opens_at, old.closes_at, old.max_participants, old.rules_id
     ) then
    raise exception 'Competition details cannot change after it opens' using errcode = 'P0001';
  end if;

  if not new.is_demo and (select c.demo_mode from public.app_config c) then
    raise exception 'Only demo competitions are allowed in demo mode' using errcode = 'P0001';
  end if;

  new.updated_at := now();
  return new;
end;
$$;

create trigger competitions_guard
  before insert or update on public.competitions
  for each row execute function private.competitions_guard();

-- Published rules are immutable; publish a new version instead.
create function private.competition_rules_guard() returns trigger
language plpgsql set search_path = '' as $$
begin
  if old.published_at is not null then
    raise exception 'Published rules cannot be changed; create a new version'
      using errcode = 'P0001';
  end if;
  return new;
end;
$$;

create trigger competition_rules_guard
  before update or delete on public.competition_rules
  for each row execute function private.competition_rules_guard();

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------

-- Counted, never typed in: active participations of approved users.
create function private.verified_participant_count(p_competition_id uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int
  from public.participations p
  join public.profiles pr on pr.id = p.user_id
  where p.competition_id = p_competition_id
    and p.status = 'active'
    and pr.account_status = 'approved';
$$;
grant execute on function private.verified_participant_count(uuid) to authenticated;

-- Participation reference like CO-7K4P-29XQ (no I, O, 0 or 1).
create function private.new_reference() returns text
language plpgsql volatile set search_path = '' as $$
declare
  v_alphabet constant text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  v_bytes bytea := extensions.gen_random_bytes(8);
  v_out text := 'CO-';
begin
  for i in 0..7 loop
    if i = 4 then
      v_out := v_out || '-';
    end if;
    v_out := v_out || substr(v_alphabet, (get_byte(v_bytes, i) % 32) + 1, 1);
  end loop;
  return v_out;
end;
$$;

-------------------------------------------------------------------------------
-- RLS and grants
-------------------------------------------------------------------------------

alter table public.competitions enable row level security;
alter table public.competition_images enable row level security;
alter table public.competition_rules enable row level security;
alter table public.participations enable row level security;
alter table public.results enable row level security;
alter table public.winners enable row level security;

revoke all on public.competitions, public.competition_images, public.competition_rules,
  public.participations, public.results, public.winners from anon, authenticated;

-- competitions: approved users read everything except drafts. Editors and
-- admins create and edit content; status only through set_competition_status().
grant select on public.competitions to authenticated;
grant insert (title, prize_title, description, prize_value_pkr, opens_at, closes_at,
              featured_rank, max_participants)
  on public.competitions to authenticated;
grant update (title, prize_title, description, prize_value_pkr, opens_at, closes_at,
              featured_rank, max_participants, rules_id)
  on public.competitions to authenticated;
grant delete on public.competitions to authenticated;

create policy "competitions: approved users read" on public.competitions
  for select to authenticated
  using (status <> 'draft' and private.is_approved_user());
create policy "competitions: editors read" on public.competitions
  for select to authenticated
  using (private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "competitions: editors create" on public.competitions
  for insert to authenticated
  with check (private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "competitions: editors update" on public.competitions
  for update to authenticated
  using (private.staff_can(array['editor', 'admin']::public.staff_role[]))
  with check (private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "competitions: editors delete drafts" on public.competitions
  for delete to authenticated
  using (status = 'draft' and private.staff_can(array['editor', 'admin']::public.staff_role[]));

-- images and rules: readable with their competition; editors manage them.
grant select, insert, update, delete on public.competition_images to authenticated;
create policy "competition_images: read with competition" on public.competition_images
  for select to authenticated
  using (exists (select 1 from public.competitions c where c.id = competition_id));
create policy "competition_images: editors write" on public.competition_images
  for all to authenticated
  using (private.staff_can(array['editor', 'admin']::public.staff_role[]))
  with check (private.staff_can(array['editor', 'admin']::public.staff_role[]));

grant select on public.competition_rules to authenticated;
grant insert (competition_id, version, eligibility, rules_text, published_at)
  on public.competition_rules to authenticated;
grant update (eligibility, rules_text, published_at) on public.competition_rules to authenticated;
grant delete on public.competition_rules to authenticated;
create policy "competition_rules: read published" on public.competition_rules
  for select to authenticated
  using (published_at is not null
         and exists (select 1 from public.competitions c where c.id = competition_id));
create policy "competition_rules: editors write" on public.competition_rules
  for all to authenticated
  using (private.staff_can(array['editor', 'admin']::public.staff_role[]))
  with check (private.staff_can(array['editor', 'admin']::public.staff_role[]));

-- participations: own rows only; created only by participate().
grant select on public.participations to authenticated;
create policy "participations: read own" on public.participations
  for select to authenticated using (user_id = (select auth.uid()));
create policy "participations: staff read" on public.participations
  for select to authenticated
  using (private.staff_can(array['support', 'admin']::public.staff_role[]));

-- results and winners: readable once published; written only by publish_result().
grant select on public.results, public.winners to authenticated;
create policy "results: approved users read" on public.results
  for select to authenticated
  using (private.is_approved_user() or private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "winners: approved users read" on public.winners
  for select to authenticated
  using (private.is_approved_user() or private.staff_can(array['editor', 'admin']::public.staff_role[]));

-------------------------------------------------------------------------------
-- Feed view for the app
-------------------------------------------------------------------------------

create view public.competition_feed with (security_invoker = true) as
select
  c.id,
  c.title,
  c.prize_title,
  c.description,
  c.prize_value_pkr,
  c.opens_at,
  c.closes_at,
  c.status,
  c.featured_rank,
  c.max_participants,
  c.is_demo,
  r.id as rules_id,
  r.version as rules_version,
  r.eligibility,
  r.rules_text,
  coalesce(
    (select jsonb_agg(jsonb_build_object('path', i.path, 'alt_text', i.alt_text) order by i.sort_order)
       from public.competition_images i where i.competition_id = c.id),
    '[]'::jsonb
  ) as images,
  private.verified_participant_count(c.id) as verified_participants,
  p.reference as my_reference,
  p.status as my_participation_status,
  p.created_at as my_participated_at
from public.competitions c
left join public.competition_rules r on r.id = c.rules_id and r.published_at is not null
left join public.participations p on p.competition_id = c.id and p.user_id = (select auth.uid())
where c.status in ('scheduled', 'open', 'closed', 'results_published');

revoke all on public.competition_feed from anon, authenticated;
grant select on public.competition_feed to authenticated;
