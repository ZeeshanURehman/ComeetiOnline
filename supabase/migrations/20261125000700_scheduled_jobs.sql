-- Scheduled jobs (pg_cron):
--   every minute   scheduled -> open at opens_at, open -> closed at closes_at
--   every 15 min   "closing in 24 hours" notice, once per competition
--   daily 03:00    purge CNIC images past the retention period (Edge Function)

create extension if not exists pg_cron;
create extension if not exists pg_net with schema extensions;

create function private.advance_competition_statuses() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_row record;
begin
  for v_row in
    update public.competitions set status = 'open'
     where status = 'scheduled' and opens_at <= now() and closes_at > now()
    returning id
  loop
    perform private.audit('auto_open', 'competition', v_row.id::text);
  end loop;

  for v_row in
    update public.competitions set status = 'closed'
     where status = 'open' and closes_at <= now()
    returning id
  loop
    perform private.audit('auto_close', 'competition', v_row.id::text);
  end loop;
end;
$$;

create function private.send_closing_notices() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_comp record;
begin
  for v_comp in
    update public.competitions
       set closing_notice_sent_at = now()
     where status = 'open'
       and closing_notice_sent_at is null
       and closes_at between now() and now() + interval '24 hours'
    returning id, title
  loop
    perform private.notify(null, 'competition', 'Closing soon',
      '"' || v_comp.title || '" closes within 24 hours.', '/competitions/' || v_comp.id);
  end loop;
end;
$$;

-- Submissions whose files are due for deletion. Called by the
-- purge-identity-files Edge Function (service role only).
create function public.identity_files_due() returns table (id uuid, front_path text, back_path text)
language sql stable security definer set search_path = '' as $$
  select s.id, s.front_path, s.back_path
  from public.identity_submissions s
  where s.status <> 'pending'
    and s.files_deleted_at is null
    and s.reviewed_at < now() - make_interval(days => (select c.cnic_retention_days from public.app_config c));
$$;
revoke execute on function public.identity_files_due() from public, anon, authenticated;
grant execute on function public.identity_files_due() to service_role;

-- Records that the files of a submission were deleted from storage.
create function public.mark_identity_files_deleted(p_ids uuid[]) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.identity_submissions
     set front_path = null, back_path = null, files_deleted_at = now()
   where id = any (p_ids) and files_deleted_at is null;
  perform private.audit('purge_identity_files', 'identity_submission', null, null,
    jsonb_build_object('count', coalesce(array_length(p_ids, 1), 0)));
end;
$$;
revoke execute on function public.mark_identity_files_deleted(uuid[]) from public, anon, authenticated;
grant execute on function public.mark_identity_files_deleted(uuid[]) to service_role;

-- Calls the purge Edge Function. The project URL and a shared secret are read
-- from Vault (see supabase/README.md); nothing secret is stored in git.
create function private.invoke_identity_purge() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_url text := (select decrypted_secret from vault.decrypted_secrets where name = 'project_url');
  v_secret text := (select decrypted_secret from vault.decrypted_secrets where name = 'cron_secret');
begin
  if v_url is null or v_secret is null then
    raise warning 'invoke_identity_purge: project_url or cron_secret missing from Vault';
    return;
  end if;
  perform net.http_post(
    url := v_url || '/functions/v1/purge-identity-files',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-cron-secret', v_secret),
    body := '{}'::jsonb
  );
end;
$$;

select cron.schedule('competition-status', '* * * * *',
  $$select private.advance_competition_statuses()$$);
select cron.schedule('competition-closing-notices', '*/15 * * * *',
  $$select private.send_closing_notices()$$);
-- 22:00 UTC = 03:00 PKT
select cron.schedule('purge-identity-files', '0 22 * * *',
  $$select private.invoke_identity_purge()$$);
