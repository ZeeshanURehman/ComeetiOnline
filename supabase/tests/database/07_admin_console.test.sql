-- Admin dashboard completion: participants, notifications, support inbox,
-- audit log access, staff roles and settings.
begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

create function pg_temp.login(p_user uuid, p_aal text default 'aal2') returns void
language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', p_aal)::text, true);
  select set_config('role', 'authenticated', true);
$$;

create function pg_temp.new_staff(p_id uuid, p_role public.staff_role) returns uuid
language plpgsql as $$
begin
  insert into auth.users (id, email) values (p_id, p_id || '@staff.test');
  insert into public.staff_roles (user_id, role) values (p_id, p_role);
  return p_id;
end $$;

select pg_temp.new_staff('a0000000-0000-0000-0000-0000000000a1', 'admin');
select pg_temp.new_staff('a0000000-0000-0000-0000-0000000000e1', 'editor');
select pg_temp.new_staff('a0000000-0000-0000-0000-0000000000c1', 'support');
select pg_temp.new_staff('a0000000-0000-0000-0000-0000000000f1', 'verification_staff');
insert into auth.users (id, email) values ('a0000000-0000-0000-0000-0000000000b1', 'new-staff@staff.test');

-- An approved user with an entry and a support request.
insert into auth.users (id, phone, phone_confirmed_at, raw_user_meta_data)
values ('a7000000-0000-0000-0000-000000000007', '923007770777', now(), '{"full_name": "Sana Akhtar Khan"}');
update public.profiles set account_status = 'cnic_pending' where id = 'a7000000-0000-0000-0000-000000000007';
insert into public.identity_submissions
  (user_id, attempt_no, cnic_hash, cnic_last4, status, date_of_birth, cnic_expiry, reviewed_by, reviewed_at)
values ('a7000000-0000-0000-0000-000000000007', 1, repeat('9', 64), '0777', 'approved',
        '1990-01-01', '2035-01-01', 'a0000000-0000-0000-0000-0000000000f1', now());
update public.profiles set account_status = 'cnic_verified', avatar_path = 'a7000000-0000-0000-0000-000000000007/a.jpg',
       accepted_terms_version = '2026-11' where id = 'a7000000-0000-0000-0000-000000000007';

select pg_temp.login('a7000000-0000-0000-0000-000000000007', 'aal1');
select public.participate((select id from public.competition_feed where title = 'Demo: Motorbike Competition'));
insert into public.support_tickets (subject) values ('Help please');
reset role;
-- Give the request a known id for the checks below.
update public.support_tickets set id = '77000000-0000-0000-0000-000000000077' where subject = 'Help please';
select pg_temp.login('a7000000-0000-0000-0000-000000000007', 'aal1');
insert into public.ticket_messages (ticket_id, body) values ('77000000-0000-0000-0000-000000000077', 'My entry is missing');
select throws_ok($$select * from public.staff_support_inbox()$$, '42501', 'Not allowed', 'app users cannot read the inbox');
reset role;

-- Participants
select is(private.public_name('Sana Akhtar Khan'), 'Sana K.', 'public names are first name and last initial');
select pg_temp.login('a0000000-0000-0000-0000-0000000000e1');
select ok(
  (select public_name = 'Sana K.' and phone_masked = '+92 3** ***0777' and reference like 'CO-%'
     from public.staff_competition_participants(
       (select id from public.competitions where title = 'Demo: Motorbike Competition'))),
  'participants show reference, public name and masked phone'
);

-- Notifications
select lives_ok(
  $$select public.staff_send_notification(null, 'competition', 'New demo competition', 'Take a look in Home.', '/home')$$,
  'editors can send a broadcast'
);
reset role;
select pg_temp.login('a0000000-0000-0000-0000-0000000000c1');
select throws_ok(
  $$select public.staff_send_notification(null, 'competition', 'x', 'y', null)$$,
  '42501', 'Not allowed', 'support staff cannot send notifications'
);
reset role;
select pg_temp.login('a7000000-0000-0000-0000-000000000007', 'aal1');
select is(
  (select count(*)::int from public.my_notifications where title = 'New demo competition'),
  1,
  'approved users receive the broadcast'
);
reset role;

-- Support inbox
select pg_temp.login('a0000000-0000-0000-0000-0000000000c1');
select ok(
  (select full_name = 'Sana Akhtar Khan' and phone_masked = '+92 3** ***0777' and messages = 1
     from public.staff_support_inbox() where ticket_id = '77000000-0000-0000-0000-000000000077'),
  'support sees the request with a masked number'
);
select lives_ok(
  $$select public.staff_reply_ticket('77000000-0000-0000-0000-000000000077', 'We are checking.', 'waiting_on_user')$$,
  'support can reply'
);
reset role;
select ok(
  (select status = 'waiting_on_user' from public.support_tickets where id = '77000000-0000-0000-0000-000000000077')
  and exists (select 1 from public.notifications
               where user_id = 'a7000000-0000-0000-0000-000000000007' and title = 'Support replied'),
  'the reply changes the status and notifies the user'
);
select pg_temp.login('a0000000-0000-0000-0000-0000000000c1', 'aal1');
select throws_ok($$select * from public.staff_support_inbox()$$, '42501', 'Not allowed',
  'the inbox needs an MFA session');
reset role;

-- Audit log
select pg_temp.login('a0000000-0000-0000-0000-0000000000a1');
select ok(
  (select count(*) from public.admin_audit_log(p_action => 'send_notification')) = 1,
  'admins can read and filter the audit log'
);
reset role;
select pg_temp.login('a0000000-0000-0000-0000-0000000000f1');
select throws_ok($$select * from public.admin_audit_log()$$, '42501', 'Not allowed',
  'other staff cannot read the audit log');
reset role;

-- Staff roles
select pg_temp.login('a0000000-0000-0000-0000-0000000000a1');
select lives_ok(
  $$select public.admin_set_staff_role('a0000000-0000-0000-0000-0000000000b1', 'editor', true)$$,
  'admins can grant a role'
);
select throws_ok(
  $$select public.admin_set_staff_role('a0000000-0000-0000-0000-0000000000a1', 'admin', false)$$,
  '42501', 'Staff cannot change their own roles', 'admins cannot change their own roles'
);
select throws_ok(
  $$select public.admin_set_staff_role('a7000000-0000-0000-0000-000000000007', 'editor', true)$$,
  'P0001', 'App users cannot be given staff roles; invite a separate staff email',
  'app accounts cannot become staff'
);
select ok(
  (select 'editor' = any (roles) from public.admin_list_staff()
    where user_id = 'a0000000-0000-0000-0000-0000000000b1'),
  'the staff list shows the new role'
);

-- Settings
select lives_ok(
  $$select public.admin_update_settings('1.2.0', false, '2026-12', 30, 3)$$,
  'admins can update settings'
);
reset role;
select ok(
  (select terms_version = '2026-12' and demo_mode from public.app_config),
  'settings change, and demo mode stays on'
);

-- Uninvited email accounts (self sign-ups) are removed after a day.
insert into auth.users (id, email, created_at) values
  ('e0000000-0000-0000-0000-0000000000e0', 'outsider@example.test', now() - interval '2 days'),
  ('e0000000-0000-0000-0000-0000000000e1', 'fresh@example.test', now());
update auth.users set created_at = now() - interval '2 days'
 where id in ('a0000000-0000-0000-0000-0000000000a1', 'a7000000-0000-0000-0000-000000000007');
select private.purge_uninvited_email_accounts();
select ok(
  not exists (select 1 from auth.users where id = 'e0000000-0000-0000-0000-0000000000e0')
  and exists (select 1 from auth.users where id = 'e0000000-0000-0000-0000-0000000000e1')
  and exists (select 1 from auth.users where id = 'a0000000-0000-0000-0000-0000000000a1')
  and exists (select 1 from auth.users where id = 'a7000000-0000-0000-0000-000000000007'),
  'old email accounts without a staff role are removed; staff, app users and new accounts stay'
);

select * from finish();
rollback;
