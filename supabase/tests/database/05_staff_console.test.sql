-- Staff console functions: role and MFA checks, masked phone numbers,
-- document view logging.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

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

select pg_temp.new_staff('f1000000-0000-0000-0000-000000000001', 'verification_staff');
select pg_temp.new_staff('f2000000-0000-0000-0000-000000000002', 'editor');
select pg_temp.new_staff('f3000000-0000-0000-0000-000000000003', 'support');

insert into auth.users (id, phone, phone_confirmed_at, raw_user_meta_data)
values ('a5000000-0000-0000-0000-000000000005', '923005550123', now(), '{"full_name": "Zara Malik"}');
update public.profiles set accepted_terms_version = '2026-11', account_status = 'cnic_pending'
 where id = 'a5000000-0000-0000-0000-000000000005';
insert into public.identity_submissions (id, user_id, attempt_no, cnic_hash, cnic_last4, front_path, back_path)
values ('5b000000-0000-0000-0000-000000000005', 'a5000000-0000-0000-0000-000000000005', 1,
        repeat('c', 64), '7788', 'a5/x/front.jpg', 'a5/x/back.jpg');

-- Users cannot read anyone's profile through staff functions.
select pg_temp.login('a5000000-0000-0000-0000-000000000005', 'aal1');
select throws_ok($$select * from public.staff_list_users()$$, '42501', 'Not allowed',
  'app users cannot list users');
select is(public.staff_my_roles(), '{}'::public.staff_role[], 'app users have no staff roles');
reset role;

-- Verification staff without MFA are refused.
select pg_temp.login('f1000000-0000-0000-0000-000000000001', 'aal1');
select throws_ok($$select * from public.staff_identity_queue()$$, '42501', 'Not allowed',
  'the review queue needs an MFA session');
reset role;

select pg_temp.login('f1000000-0000-0000-0000-000000000001');
select is(
  (select count(*)::int from public.staff_identity_queue()
    where submission_id = '5b000000-0000-0000-0000-000000000005'),
  1,
  'verification staff see pending submissions'
);
select is(
  (select phone_masked from public.staff_identity_queue()
    where submission_id = '5b000000-0000-0000-0000-000000000005'),
  '+92 3** ***0123',
  'phone numbers are masked'
);
select ok(
  (select files_available and cnic_last4 = '7788' and previous_attempts = 0
     from public.staff_identity_submission('5b000000-0000-0000-0000-000000000005')),
  'submission details show last 4 digits and whether images exist'
);
select is(
  (select count(*)::int from public.profiles),
  0,
  'staff cannot select profiles directly (raw numbers stay hidden)'
);
select is(public.staff_my_roles(), array['verification_staff']::public.staff_role[], 'staff see their own roles');
reset role;

select pg_temp.login('f2000000-0000-0000-0000-000000000002');
select throws_ok($$select * from public.staff_identity_queue()$$, '42501', 'Not allowed',
  'editors cannot see CNIC submissions');
reset role;

select pg_temp.login('f3000000-0000-0000-0000-000000000003');
select is(
  (select phone_masked from public.staff_list_users('4') where id = 'a5000000-0000-0000-0000-000000000005'),
  null,
  'a single digit is not a phone search'
);
select is(
  (select full_name from public.staff_list_users('0123')),
  'Zara Malik',
  'support can find a user by the last 4 digits'
);
reset role;

select ok(
  not has_function_privilege('authenticated', 'public.record_document_view(uuid, uuid, text, text)', 'execute'),
  'only the identity-view function can record document views'
);

set local role service_role;
select public.record_document_view('f1000000-0000-0000-0000-000000000001',
  '5b000000-0000-0000-0000-000000000005', 'front', '203.0.113.7');
reset role;
select ok(
  exists (select 1 from public.document_access_log
           where staff_id = 'f1000000-0000-0000-0000-000000000001' and file = 'front'
             and ip = '203.0.113.7'::inet)
  and exists (select 1 from public.audit_log
               where action = 'view_identity_document' and actor_role = 'verification_staff'),
  'every image view is logged with staff, file and IP, and audited'
);

select * from finish();
rollback;
