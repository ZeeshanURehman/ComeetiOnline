-- Staff sign in with email, so the email provider stays enabled. Supabase
-- cannot allow email login while blocking email self-sign-up for that
-- provider only, so an outsider could create an email account. Such an
-- account has no profile and no staff role: RLS and every function give it
-- nothing. This daily job deletes email accounts that still have no staff
-- role one day after creation (invited staff get their role at invitation).

create function private.purge_uninvited_email_accounts() returns int
language plpgsql security definer set search_path = '' as $$
declare
  v_ids uuid[];
begin
  select coalesce(array_agg(u.id), '{}') into v_ids
    from auth.users u
   where (u.phone is null or u.phone = '')
     and u.created_at < now() - interval '1 day'
     and not exists (select 1 from public.staff_roles sr where sr.user_id = u.id)
     and not exists (select 1 from public.profiles p where p.id = u.id);

  if array_length(v_ids, 1) > 0 then
    delete from auth.users where id = any (v_ids);
    perform private.audit('purge_uninvited_email_accounts', 'auth_user', null, null,
      jsonb_build_object('count', array_length(v_ids, 1)));
  end if;
  return coalesce(array_length(v_ids, 1), 0);
end;
$$;

revoke execute on function private.purge_uninvited_email_accounts() from public, anon, authenticated;

-- 21:30 UTC = 02:30 PKT
select cron.schedule('purge-uninvited-email-accounts', '30 21 * * *',
  $$select private.purge_uninvited_email_accounts()$$);
