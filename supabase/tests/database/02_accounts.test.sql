-- Sign-up, WhatsApp verification, profile rules, CNIC review, suspension
-- and the audit log.
begin;
create extension if not exists pgtap with schema extensions;
select plan(32);

-- Helpers (this transaction only) --------------------------------------------

create function pg_temp.login(p_user uuid, p_aal text default 'aal1') returns void
language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', p_aal)::text, true);
  select set_config('role', 'authenticated', true);
$$;

create function pg_temp.new_staff(p_role public.staff_role) returns uuid
language plpgsql as $$
declare v_id uuid := gen_random_uuid();
begin
  insert into auth.users (id, email) values (v_id, v_id || '@staff.test');
  insert into public.staff_roles (user_id, role) values (v_id, p_role);
  return v_id;
end $$;

-- Sign-up -------------------------------------------------------------------

insert into auth.users (id, phone, raw_user_meta_data)
values ('11111111-1111-1111-1111-111111111111', '923001110001', '{"full_name": "Sana Akhtar"}');

select is(
  (select account_status::text from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'otp_pending',
  'phone sign-up with a name creates an otp_pending profile'
);
select is(
  (select whatsapp_e164 from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  '+923001110001',
  'WhatsApp number is stored in E.164'
);

insert into auth.users (id, phone)
values ('22222222-2222-2222-2222-222222222222', '923001110002');
select is(
  (select account_status::text from public.profiles where id = '22222222-2222-2222-2222-222222222222'),
  'incomplete',
  'phone sign-up without a name is incomplete'
);

select throws_ok(
  $$insert into auth.users (id, phone) values (gen_random_uuid(), '447700900123')$$,
  'P0001', 'Only Pakistani mobile numbers (+92 3XX XXXXXXX) can register',
  'non-Pakistani numbers cannot register (no code is sent abroad)'
);

insert into auth.users (id, email) values ('33333333-3333-3333-3333-333333333333', 'staff@example.test');
select is(
  (select count(*)::int from public.profiles where id = '33333333-3333-3333-3333-333333333333'),
  0,
  'email (staff) accounts get no profile'
);

-- WhatsApp verification -----------------------------------------------------

update auth.users set phone_confirmed_at = now() where id = '11111111-1111-1111-1111-111111111111';
select is(
  (select account_status::text from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'otp_verified',
  'confirming the phone in Auth moves otp_pending to otp_verified'
);
select ok(
  (select phone_verified_at is not null from public.profiles where id = '11111111-1111-1111-1111-111111111111'),
  'phone_verified_at is recorded'
);

-- Profile access ------------------------------------------------------------

select pg_temp.login('11111111-1111-1111-1111-111111111111');

select is((select count(*)::int from public.profiles), 1, 'a user sees only their own profile');

select throws_ok(
  $$update public.profiles set account_status = 'approved' where id = '11111111-1111-1111-1111-111111111111'$$,
  '42501', null,
  'a user cannot change their own account status'
);

select lives_ok(
  $$update public.profiles set full_name = 'Sana A. Akhtar' where id = '11111111-1111-1111-1111-111111111111'$$,
  'a user can change their name before CNIC review'
);

update public.profiles set full_name = 'Hacked' where id = '22222222-2222-2222-2222-222222222222';
reset role;
select is(
  (select full_name from public.profiles where id = '22222222-2222-2222-2222-222222222222'),
  '',
  'a user cannot change another user''s profile'
);

select pg_temp.login('22222222-2222-2222-2222-222222222222');
select is(
  public.submit_basic_details('Bilal Raza', '2026-11')::text,
  'otp_pending',
  'submitting details completes an incomplete, unverified profile as otp_pending'
);
select throws_ok(
  $$select public.submit_basic_details('Bilal Raza', '1999-01')$$,
  'P0001', 'Please accept the current terms',
  'details require the current terms version'
);
reset role;

select throws_ok(
  $$update public.profiles set account_status = 'approved' where id = '22222222-2222-2222-2222-222222222222'$$,
  'P0001', 'Invalid account status change: otp_pending -> approved',
  'even the database owner cannot skip verification steps'
);

-- CNIC review ---------------------------------------------------------------

update public.profiles
   set account_status = 'cnic_pending', accepted_terms_version = '2026-11'
 where id = '11111111-1111-1111-1111-111111111111';
insert into public.identity_submissions (id, user_id, attempt_no, cnic_hash, cnic_last4)
values ('aaaaaaaa-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 1,
        repeat('a', 64), '1234');

select pg_temp.login('11111111-1111-1111-1111-111111111111');
select throws_ok(
  $$update public.profiles set full_name = 'Someone Else' where id = '11111111-1111-1111-1111-111111111111'$$,
  'P0001', 'Name can no longer be changed',
  'the name is locked once the CNIC is under review'
);
select is(
  (select status::text from public.identity_submissions),
  'pending',
  'a user can read the status of their own submission'
);
select throws_ok(
  $$select cnic_hash from public.identity_submissions$$,
  '42501', null,
  'a user cannot read the CNIC hash'
);
reset role;

select pg_temp.login(pg_temp.new_staff('verification_staff'), 'aal1');
select throws_ok(
  $$select public.review_identity('aaaaaaaa-0000-0000-0000-000000000001', 'approved', null, null, '1990-01-01', '2030-01-01')$$,
  '42501', 'Not allowed',
  'review needs an MFA (aal2) session'
);
reset role;

select pg_temp.login(pg_temp.new_staff('editor'), 'aal2');
select throws_ok(
  $$select public.review_identity('aaaaaaaa-0000-0000-0000-000000000001', 'approved', null, null, '1990-01-01', '2030-01-01')$$,
  '42501', 'Not allowed',
  'editors cannot review CNICs'
);
reset role;

select pg_temp.login(pg_temp.new_staff('verification_staff'), 'aal2');
select throws_ok(
  $$select public.review_identity('aaaaaaaa-0000-0000-0000-000000000001', 'approved', null, null, '2015-01-01', '2030-01-01')$$,
  'P0001', 'Below the minimum age; reject it as underage',
  'under-18 CNICs cannot be approved'
);
select is(
  public.review_identity('aaaaaaaa-0000-0000-0000-000000000001', 'approved', null, null, '1990-01-01', '2030-01-01')::text,
  'cnic_verified',
  'approval verifies the CNIC; account waits for a profile picture'
);
reset role;

select pg_temp.login('11111111-1111-1111-1111-111111111111');
update public.profiles set avatar_path = '11111111-1111-1111-1111-111111111111/avatar.jpg'
 where id = '11111111-1111-1111-1111-111111111111';
select is(
  (select account_status::text from public.profiles),
  'approved',
  'adding the last mandatory item approves the account automatically'
);
reset role;

-- Duplicate CNIC on a second account is refused.
update public.profiles set account_status = 'otp_verified' where id = '22222222-2222-2222-2222-222222222222';
update auth.users set phone_confirmed_at = now() where id = '22222222-2222-2222-2222-222222222222';
update public.profiles set account_status = 'cnic_pending' where id = '22222222-2222-2222-2222-222222222222';
insert into public.identity_submissions (id, user_id, attempt_no, cnic_hash, cnic_last4)
values ('aaaaaaaa-0000-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 1,
        repeat('a', 64), '1234');

select pg_temp.login(pg_temp.new_staff('verification_staff'), 'aal2');
select throws_ok(
  $$select public.review_identity('aaaaaaaa-0000-0000-0000-000000000002', 'approved', null, null, '1991-01-01', '2031-01-01')$$,
  '23505', 'This CNIC is already verified on another account; reject it as duplicate',
  'the same CNIC cannot verify two accounts'
);
select is(
  public.review_identity('aaaaaaaa-0000-0000-0000-000000000002', 'rejected', 'duplicate', null)::text,
  'cnic_rejected',
  'rejection moves the account to cnic_rejected'
);
reset role;

select is(
  (select count(*)::int from public.notifications
    where user_id = '22222222-2222-2222-2222-222222222222' and type = 'verification'),
  1,
  'the user is notified about the rejection'
);

-- Suspension ----------------------------------------------------------------

select pg_temp.login(pg_temp.new_staff('admin'), 'aal2');
select is(
  public.set_account_suspension('11111111-1111-1111-1111-111111111111', true, 'Test suspension')::text,
  'suspended',
  'an admin can suspend an account'
);
select is(
  public.set_account_suspension('11111111-1111-1111-1111-111111111111', false, 'Test restore')::text,
  'approved',
  'lifting a suspension restores the previous status'
);
reset role;

-- Audit log -----------------------------------------------------------------

select ok(
  (select count(*) from public.audit_log where action = 'review_identity') = 2
  and (select count(*) from public.audit_log where action in ('suspend', 'unsuspend')) = 2
  and (select count(*) from public.audit_log where action = 'phone_verified') >= 1,
  'reviews, suspensions and phone verification are audited'
);
select ok(
  (select bool_and(actor_role = 'verification_staff') from public.audit_log where action = 'review_identity'),
  'audit rows record the staff role'
);

select pg_temp.login('11111111-1111-1111-1111-111111111111');
select throws_ok($$select * from public.audit_log$$, '42501', null, 'users cannot read the audit log');
reset role;

select throws_ok(
  $$update public.audit_log set reason = 'edited'$$,
  '42501', 'audit_log is append-only',
  'the audit log cannot be edited, even by the database owner'
);
select throws_ok(
  $$delete from public.audit_log$$,
  '42501', 'audit_log is append-only',
  'the audit log cannot be deleted, even by the database owner'
);

select * from finish();
rollback;
