-- Competitions, participation, results and notifications.
begin;
create extension if not exists pgtap with schema extensions;
select plan(30);

-- Helpers (this transaction only) --------------------------------------------

create function pg_temp.login(p_user uuid, p_aal text default 'aal1') returns void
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

-- A WhatsApp-verified user, optionally taken all the way to approved with
-- the given date of birth.
create function pg_temp.new_user(p_id uuid, p_phone text, p_dob date default null) returns uuid
language plpgsql as $$
begin
  insert into auth.users (id, phone, phone_confirmed_at, raw_user_meta_data)
  values (p_id, p_phone, now(), '{"full_name": "Test User"}');
  if p_dob is not null then
    update public.profiles set account_status = 'cnic_pending' where id = p_id;
    insert into public.identity_submissions
      (user_id, attempt_no, cnic_hash, cnic_last4, status, date_of_birth, cnic_expiry, reviewed_by, reviewed_at)
    values (p_id, 1, encode(extensions.digest(p_phone, 'sha256'), 'hex'), '0000', 'approved',
            p_dob, '2035-01-01', 'eeeeeeee-0000-0000-0000-00000000000e', now());
    update public.profiles
       set account_status = 'cnic_verified', avatar_path = p_id || '/a.jpg',
           accepted_terms_version = '2026-11'
     where id = p_id;
  end if;
  return p_id;
end $$;

select pg_temp.new_staff('eeeeeeee-0000-0000-0000-00000000000e', 'editor');
select pg_temp.new_staff('adadadad-0000-0000-0000-0000000000ad', 'admin');
select pg_temp.new_user('a1000000-0000-0000-0000-000000000001', '923002220001', '1990-05-05');
select pg_temp.new_user('a2000000-0000-0000-0000-000000000002', '923002220002', '1992-05-05');
select pg_temp.new_user('a3000000-0000-0000-0000-000000000003', '923002220003', '1993-05-05');
select pg_temp.new_user('b0000000-0000-0000-0000-00000000000b', '923002220004');

select is(
  (select account_status::text from public.profiles where id = 'a1000000-0000-0000-0000-000000000001'),
  'approved',
  'test users are approved'
);

-- Editors create competitions -----------------------------------------------

select pg_temp.login('eeeeeeee-0000-0000-0000-00000000000e', 'aal2');

insert into public.competitions (title, prize_title, description, prize_value_pkr, opens_at, closes_at, max_participants)
values ('Test Competition', 'Test Prize', 'Demo only', 150000, now() - interval '1 hour', now() + interval '1 day', 2);

select is(
  (select status::text from public.competitions where title = 'Test Competition'),
  'draft',
  'new competitions start as draft'
);
select ok(
  (select is_demo from public.competitions where title = 'Test Competition'),
  'competitions are demo by default'
);

select throws_ok(
  $$update public.competitions set is_demo = false where title = 'Test Competition'$$,
  '42501', null,
  'editors cannot mark a competition as real'
);
select throws_ok(
  $$update public.competitions set status = 'open' where title = 'Test Competition'$$,
  '42501', null,
  'status cannot be set by a direct update'
);

insert into public.competition_rules (competition_id, version, rules_text)
select id, 1, 'Demo rules: free to enter. No real prize.' from public.competitions where title = 'Test Competition';

select throws_ok(
  $$select public.set_competition_status((select id from public.competitions where title = 'Test Competition'), 'scheduled')$$,
  'P0001', 'Publish the competition rules first',
  'a competition needs published rules before it is scheduled'
);

update public.competition_rules set published_at = now()
 where competition_id = (select id from public.competitions where title = 'Test Competition');
update public.competitions
   set rules_id = (select r.id from public.competition_rules r join public.competitions c on c.id = r.competition_id
                    where c.title = 'Test Competition')
 where title = 'Test Competition';

select lives_ok(
  $$select public.set_competition_status((select id from public.competitions where title = 'Test Competition'), 'scheduled')$$,
  'editor schedules the competition'
);
select throws_ok(
  $$update public.competition_rules set rules_text = 'Changed after publishing' where version = 1
      and competition_id = (select id from public.competitions where title = 'Test Competition')$$,
  'P0001', 'Published rules cannot be changed; create a new version',
  'published rules are immutable'
);
reset role;

-- Status changes on schedule (pg_cron job body).
select private.advance_competition_statuses();
select is(
  (select status::text from public.competitions where title = 'Test Competition'),
  'open',
  'the scheduled job opens a competition at opens_at'
);

select pg_temp.login('eeeeeeee-0000-0000-0000-00000000000e', 'aal2');
select throws_ok(
  $$update public.competitions set prize_value_pkr = 1 where title = 'Test Competition'$$,
  'P0001', 'Competition details cannot change after it opens',
  'prize details are frozen once open'
);
reset role;

-- Visibility ----------------------------------------------------------------

insert into public.competitions (title, prize_title, prize_value_pkr, opens_at, closes_at)
values ('Hidden Draft', 'Draft Prize', 1000, now(), now() + interval '2 days');

select pg_temp.login('a1000000-0000-0000-0000-000000000001');
select is(
  (select count(*)::int from public.competition_feed where title in ('Test Competition', 'Hidden Draft')),
  1,
  'approved users see published competitions but not drafts'
);
reset role;

select pg_temp.login('b0000000-0000-0000-0000-00000000000b');
select is(
  (select count(*)::int from public.competition_feed),
  0,
  'users who are not approved see no competitions'
);
select throws_ok(
  $$select public.participate((select id from public.competitions where title = 'Test Competition'))$$,
  '42501', 'Your account is not approved',
  'users who are not approved cannot participate'
);
reset role;

-- Participation -------------------------------------------------------------

select pg_temp.login('a1000000-0000-0000-0000-000000000001');
select matches(
  public.participate((select id from public.competition_feed where title = 'Test Competition')),
  '^CO-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$',
  'participating returns a reference like CO-7K4P-29XQ'
);
select throws_ok(
  $$select public.participate((select id from public.competition_feed where title = 'Test Competition'))$$,
  '23505', 'You are already participating',
  'a user can participate only once'
);
select throws_ok(
  $$insert into public.participations (reference, competition_id, user_id, rules_id)
    select 'CO-AAAA-BBBB', id, 'a1000000-0000-0000-0000-000000000001', rules_id
      from public.competition_feed where title = 'Test Competition'$$,
  '42501', null,
  'participations cannot be inserted directly'
);
select ok(
  (select my_reference is not null from public.competition_feed where title = 'Test Competition'),
  'the feed shows the user''s own reference'
);
reset role;

select pg_temp.login('a2000000-0000-0000-0000-000000000002');
select lives_ok(
  $$select public.participate((select id from public.competition_feed where title = 'Test Competition'))$$,
  'a second user participates'
);
select is(
  (select count(*)::int from public.participations),
  1,
  'users see only their own participations'
);
select is(
  (select verified_participants from public.competition_feed where title = 'Test Competition'),
  2,
  'verified participants are counted, not typed in'
);
reset role;

select pg_temp.login('a3000000-0000-0000-0000-000000000003');
select throws_ok(
  $$select public.participate((select id from public.competition_feed where title = 'Test Competition'))$$,
  'P0001', 'This competition is full',
  'the participant cap is enforced'
);
reset role;

-- Closing notice and results ------------------------------------------------

update public.competitions set closing_notice_sent_at = null where title = 'Test Competition';
select private.send_closing_notices();
select pg_temp.login('a3000000-0000-0000-0000-000000000003');
select is(
  (select count(*)::int from public.notifications where user_id is null and title = 'Closing soon'
     and body like '%Test Competition%'),
  1,
  'approved users get the "closing soon" broadcast'
);
select lives_ok($$select public.mark_notifications_read()$$, 'users can mark all notifications read');
select is(
  (select count(*)::int from public.notification_reads where user_id = 'a3000000-0000-0000-0000-000000000003'),
  (select count(*)::int from public.notifications where user_id is null),
  'broadcast read state is stored per user'
);
reset role;

select pg_temp.login('adadadad-0000-0000-0000-0000000000ad', 'aal2');
select throws_ok(
  $$select public.publish_result((select id from public.competitions where title = 'Test Competition'), 'Demo',
      jsonb_build_array(jsonb_build_object('participation_id', gen_random_uuid(), 'display_name', 'Ali K.', 'city', 'Lahore', 'position', 1)))$$,
  'P0001', 'Results can only be published for a closed competition',
  'results need a closed competition'
);
select lives_ok(
  $$select public.set_competition_status((select id from public.competitions where title = 'Test Competition'), 'closed')$$,
  'admin closes the competition'
);
select throws_ok(
  $$select public.publish_result((select id from public.competitions where title = 'Test Competition'), 'Demo',
      jsonb_build_array(jsonb_build_object('participation_id', gen_random_uuid(), 'display_name', 'Ali K.', 'city', 'Lahore', 'position', 1)))$$,
  'P0001', 'Winners must be active participants of this competition',
  'winners must be real participants'
);
select lives_ok(
  $$select public.publish_result(
      (select id from public.competitions where title = 'Test Competition'), 'Demo result',
      (select jsonb_build_array(jsonb_build_object('participation_id', p.id, 'display_name', 'Ali K.', 'city', 'Lahore', 'position', 1))
         from public.participations p
         join public.competitions c on c.id = p.competition_id
        where c.title = 'Test Competition' and p.user_id = 'a1000000-0000-0000-0000-000000000001'))$$,
  'admin publishes a result naming a participant'
);
reset role;

select ok(
  (select r.is_demo and w.is_demo
     from public.results r join public.winners w on w.competition_id = r.competition_id
     join public.competitions c on c.id = r.competition_id
    where c.title = 'Test Competition'),
  'results and winners are marked demo'
);

select pg_temp.login('a2000000-0000-0000-0000-000000000002');
select is(
  (select count(*)::int from public.notifications where type = 'result' and user_id = 'a2000000-0000-0000-0000-000000000002'),
  1,
  'participants are notified when the result is published'
);
reset role;

select * from finish();
rollback;
