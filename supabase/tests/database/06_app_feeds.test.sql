-- App read models: each user sees only their own entries and notification
-- state; results show winners without personal data.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

create function pg_temp.login(p_user uuid) returns void
language sql as $$
  select set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated', 'aal', 'aal1')::text, true);
  select set_config('role', 'authenticated', true);
$$;

create function pg_temp.approved_user(p_id uuid, p_phone text) returns uuid
language plpgsql as $$
begin
  insert into auth.users (id, phone, phone_confirmed_at, raw_user_meta_data)
  values (p_id, p_phone, now(), '{"full_name": "Feed User"}');
  update public.profiles set account_status = 'cnic_pending' where id = p_id;
  insert into public.identity_submissions
    (user_id, attempt_no, cnic_hash, cnic_last4, status, date_of_birth, cnic_expiry, reviewed_by, reviewed_at)
  values (p_id, 1, encode(extensions.digest(p_phone, 'sha256'), 'hex'), '0000', 'approved',
          '1990-01-01', '2035-01-01', 'd0d0d0d0-0000-0000-0000-000000000000', now());
  update public.profiles set account_status = 'cnic_verified', avatar_path = p_id || '/a.jpg',
         accepted_terms_version = '2026-11' where id = p_id;
  return p_id;
end $$;

insert into auth.users (id, email) values ('d0d0d0d0-0000-0000-0000-000000000000', 'reviewer@feed.test');
select pg_temp.approved_user('e1000000-0000-0000-0000-000000000001', '923006660001');
select pg_temp.approved_user('e2000000-0000-0000-0000-000000000002', '923006660002');

-- An open demo competition (from seed) to join.
select pg_temp.login('e1000000-0000-0000-0000-000000000001');
select public.participate((select id from public.competition_feed where title = 'Demo: Smart TV Competition'));

select is(
  (select count(*)::int from public.my_participations),
  1,
  'My Games lists the user''s own entry'
);
select ok(
  (select image_path = 'demo/smart-tv.jpg' and competition_status = 'open' and is_demo
     from public.my_participations),
  'entries include the prize image, competition status and Demo flag'
);
reset role;

select pg_temp.login('e2000000-0000-0000-0000-000000000002');
select is((select count(*)::int from public.my_participations), 0, 'other users'' entries are not visible');
reset role;

-- Close the competition and publish a demo result naming user 1.
insert into auth.users (id, email) values ('ad000000-0000-0000-0000-0000000000ad', 'admin@feed.test');
insert into public.staff_roles (user_id, role) values ('ad000000-0000-0000-0000-0000000000ad', 'admin');
update public.competitions set status = 'closed' where title = 'Demo: Smart TV Competition';
select set_config('request.jwt.claims',
  '{"sub": "ad000000-0000-0000-0000-0000000000ad", "role": "authenticated", "aal": "aal2"}', true);
set local role authenticated;
select public.publish_result(
  (select id from public.competitions where title = 'Demo: Smart TV Competition'),
  'Demo result',
  (select jsonb_build_array(jsonb_build_object('participation_id', p.id, 'display_name', 'Feed U.', 'city', 'Karachi', 'position', 1))
     from public.participations p where p.user_id = 'e1000000-0000-0000-0000-000000000001'));
reset role;

select pg_temp.login('e2000000-0000-0000-0000-000000000002');
select is(
  (select winners -> 0 ->> 'display_name' from public.result_feed where title = 'Demo: Smart TV Competition'),
  'Feed U.',
  'results show the winner''s display name'
);
select ok(
  (select is_demo and winners::text not like '%9230%' and winners::text not like '%user_id%'
     from public.result_feed where title = 'Demo: Smart TV Competition'),
  'results are marked demo and carry no phone or user id'
);
reset role;

-- Notifications: broadcast read state is per user.
insert into public.notifications (id, user_id, type, title, body)
values ('b0000000-0000-0000-0000-00000000000b', null, 'competition', 'Broadcast', 'Hello everyone');

select pg_temp.login('e1000000-0000-0000-0000-000000000001');
select is(
  (select is_read from public.my_notifications where id = 'b0000000-0000-0000-0000-00000000000b'),
  false,
  'a new broadcast is unread'
);
select public.mark_notifications_read(array['b0000000-0000-0000-0000-00000000000b']::uuid[]);
select is(
  (select is_read from public.my_notifications where id = 'b0000000-0000-0000-0000-00000000000b'),
  true,
  'marking it read shows as read for this user'
);
reset role;

select pg_temp.login('e2000000-0000-0000-0000-000000000002');
select is(
  (select is_read from public.my_notifications where id = 'b0000000-0000-0000-0000-00000000000b'),
  false,
  'another user still sees it unread'
);
reset role;

select ok(
  not has_function_privilege('authenticated', 'public.record_account_deletion(uuid)', 'execute'),
  'only the delete-account function can record a deletion'
);

select * from finish();
rollback;
