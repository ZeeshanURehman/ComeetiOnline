-- CNIC submission functions used by the identity-upload Edge Function.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

-- A WhatsApp-verified user with details and terms.
insert into auth.users (id, phone, phone_confirmed_at, raw_user_meta_data)
values ('c1000000-0000-0000-0000-000000000001', '923004440001', now(), '{"full_name": "Ayesha Khan"}');
-- Verified number but no terms accepted yet.
insert into auth.users (id, phone, phone_confirmed_at, raw_user_meta_data)
values ('c2000000-0000-0000-0000-000000000002', '923004440002', now(), '{"full_name": "Usman Ali"}');
-- Signed up, code not yet confirmed.
insert into auth.users (id, phone, raw_user_meta_data)
values ('c3000000-0000-0000-0000-000000000003', '923004440003', '{"full_name": "Hina Shah"}');
update public.profiles set accepted_terms_version = '2026-11'
 where id in ('c1000000-0000-0000-0000-000000000001', 'c3000000-0000-0000-0000-000000000003');

select ok(
  not has_function_privilege('authenticated', 'public.record_identity_submission(uuid, uuid, text, text, text, text, text)', 'execute')
  and not has_function_privilege('authenticated', 'public.identity_submission_precheck(uuid, text)', 'execute')
  and has_function_privilege('service_role', 'public.record_identity_submission(uuid, uuid, text, text, text, text, text)', 'execute'),
  'only the service role (Edge Function) can record submissions'
);

set local role service_role;

select throws_ok(
  $$select public.identity_submission_precheck('c3000000-0000-0000-0000-000000000003', repeat('b', 64))$$,
  'P0001', 'Your account is not ready for CNIC upload',
  'an unconfirmed number cannot upload a CNIC'
);
select throws_ok(
  $$select public.identity_submission_precheck('c2000000-0000-0000-0000-000000000002', repeat('b', 64))$$,
  'P0001', 'Complete your details before uploading your CNIC',
  'terms must be accepted before upload'
);
select is(
  public.identity_submission_precheck('c1000000-0000-0000-0000-000000000001', repeat('b', 64)),
  1,
  'precheck returns the attempt number'
);
select throws_ok(
  $$select public.record_identity_submission('c1000000-0000-0000-0000-000000000001',
      'd0000000-0000-0000-0000-000000000001', repeat('b', 64), '4321',
      'someone-else/x/front.jpg', 'c1000000-0000-0000-0000-000000000001/d0000000-0000-0000-0000-000000000001/back.jpg',
      'cnic-consent-v1')$$,
  'P0001', 'Unexpected file paths',
  'files must be in the user''s own submission folder'
);
select is(
  public.record_identity_submission('c1000000-0000-0000-0000-000000000001',
    'd0000000-0000-0000-0000-000000000001', repeat('b', 64), '4321',
    'c1000000-0000-0000-0000-000000000001/d0000000-0000-0000-0000-000000000001/front.jpg',
    'c1000000-0000-0000-0000-000000000001/d0000000-0000-0000-0000-000000000001/back.jpg',
    'cnic-consent-v1'),
  1,
  'recording the first submission returns attempt 1'
);
reset role;

select is(
  (select account_status::text from public.profiles where id = 'c1000000-0000-0000-0000-000000000001'),
  'cnic_pending',
  'the account moves to cnic_pending'
);
select is(
  (select consent_version from public.identity_submissions where id = 'd0000000-0000-0000-0000-000000000001'),
  'cnic-consent-v1',
  'the consent version is stored with the submission'
);
select ok(
  exists (select 1 from public.audit_log where action = 'submit_identity'
            and actor_id = 'c1000000-0000-0000-0000-000000000001' and actor_role = 'user')
  and exists (select 1 from public.notifications where user_id = 'c1000000-0000-0000-0000-000000000001'
                and title = 'CNIC received'),
  'the submission is audited and the user is notified'
);

set local role service_role;
select throws_ok(
  $$select public.identity_submission_precheck('c1000000-0000-0000-0000-000000000001', repeat('b', 64))$$,
  'P0001', 'Your account is not ready for CNIC upload',
  'no second upload while one is pending'
);
reset role;

-- After a rejection the user may try again.
update public.identity_submissions set status = 'rejected', rejection_reason = 'blurry', reviewed_at = now()
 where id = 'd0000000-0000-0000-0000-000000000001';
update public.profiles set account_status = 'cnic_rejected' where id = 'c1000000-0000-0000-0000-000000000001';

set local role service_role;
select is(
  public.identity_submission_precheck('c1000000-0000-0000-0000-000000000001', repeat('b', 64)),
  2,
  'after a rejection the user can upload again'
);
reset role;

-- Attempts 2 and 3 also rejected: the limit (3) is reached.
insert into public.identity_submissions (user_id, attempt_no, cnic_hash, cnic_last4, status, rejection_reason, reviewed_at)
values ('c1000000-0000-0000-0000-000000000001', 2, repeat('b', 64), '4321', 'rejected', 'blurry', now()),
       ('c1000000-0000-0000-0000-000000000001', 3, repeat('b', 64), '4321', 'rejected', 'other', now());

set local role service_role;
select throws_ok(
  $$select public.identity_submission_precheck('c1000000-0000-0000-0000-000000000001', repeat('b', 64))$$,
  'P0001', 'You have used all CNIC upload attempts. Please contact support.',
  'uploads stop after the maximum number of attempts'
);
reset role;

-- A CNIC already approved on another account cannot be used again.
update public.app_config set max_cnic_attempts = 10;
insert into auth.users (id, email) values ('c9000000-0000-0000-0000-000000000009', 'reviewer@staff.test');
insert into public.identity_submissions
  (user_id, attempt_no, cnic_hash, cnic_last4, status, date_of_birth, cnic_expiry, reviewed_by, reviewed_at)
values ('c2000000-0000-0000-0000-000000000002', 1, repeat('e', 64), '9999', 'approved',
        '1990-01-01', '2035-01-01', 'c9000000-0000-0000-0000-000000000009', now());

set local role service_role;
select throws_ok(
  $$select public.identity_submission_precheck('c1000000-0000-0000-0000-000000000001', repeat('e', 64))$$,
  '23505', 'This CNIC is already registered to another account.',
  'a CNIC verified on another account is refused'
);
select throws_ok(
  $$select public.identity_submission_precheck('c1000000-0000-0000-0000-000000000001', 'not-a-hash')$$,
  'P0001', 'Invalid CNIC reference',
  'the CNIC reference must be a hash, never the number itself'
);
reset role;

select * from finish();
rollback;
