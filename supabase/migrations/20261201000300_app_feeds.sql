-- Read models for the app's tabs. All are security_invoker views, so the
-- caller's RLS applies: approved users see published competitions, their own
-- participations, published results, and their own or broadcast notifications.

-- My Games: the user's own participations with the competition summary.
create view public.my_participations with (security_invoker = true) as
select
  p.id,
  p.reference,
  p.status,
  p.created_at,
  c.id as competition_id,
  c.title,
  c.prize_title,
  c.prize_value_pkr,
  c.status as competition_status,
  c.closes_at,
  c.is_demo,
  (select i.path from public.competition_images i
    where i.competition_id = c.id order by i.sort_order limit 1) as image_path
from public.participations p
join public.competitions c on c.id = p.competition_id
where p.user_id = (select auth.uid());

-- Results: published results with their winners (display name and city only).
create view public.result_feed with (security_invoker = true) as
select
  r.competition_id,
  r.announced_at,
  r.summary,
  r.is_demo,
  c.title,
  c.prize_title,
  c.prize_value_pkr,
  (select i.path from public.competition_images i
    where i.competition_id = c.id order by i.sort_order limit 1) as image_path,
  coalesce(
    (select jsonb_agg(jsonb_build_object('display_name', w.display_name, 'city', w.city, 'position', w.position)
                      order by w.position)
       from public.winners w where w.competition_id = r.competition_id),
    '[]'::jsonb
  ) as winners
from public.results r
join public.competitions c on c.id = r.competition_id;

-- Notifications with one read flag per user, also for broadcasts.
create view public.my_notifications with (security_invoker = true) as
select
  n.id,
  n.type,
  n.title,
  n.body,
  n.link,
  n.created_at,
  coalesce(n.read_at, nr.read_at) is not null as is_read
from public.notifications n
left join public.notification_reads nr
  on nr.notification_id = n.id and nr.user_id = (select auth.uid());

revoke all on public.my_participations, public.result_feed, public.my_notifications from anon, authenticated;
grant select on public.my_participations, public.result_feed, public.my_notifications to authenticated;

-- Account deletion (delete-account Edge Function, service role only): files
-- are removed by the function; this records the deletion before the auth
-- user (and with it the profile and CNIC records) is deleted. Participations
-- stay, anonymised (user_id set to null), for audit and results integrity.
create function public.record_account_deletion(p_user_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.audit_log (actor_id, actor_role, action, entity, entity_id, after)
  values (p_user_id, 'user', 'delete_account', 'profile', p_user_id::text,
          jsonb_build_object('participations_kept', (
            select count(*) from public.participations where user_id = p_user_id)));
end;
$$;

revoke execute on function public.record_account_deletion(uuid) from public, anon, authenticated;
grant execute on function public.record_account_deletion(uuid) to service_role;

-- Live notifications in the app (RLS applies to realtime as well).
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$$;
