-- Database-wide security checks (proposal section 10).
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

select is(
  (select count(*)::int from pg_tables where schemaname = 'public' and not rowsecurity),
  0,
  'RLS is enabled on every table in public'
);

select is(
  (select count(*)::int from information_schema.role_table_grants
    where table_schema = 'public' and grantee = 'anon'
      and privilege_type in ('INSERT', 'UPDATE', 'DELETE', 'TRUNCATE')),
  0,
  'anon cannot write to any public table'
);

select is(
  (select coalesce(string_agg(table_name::text, ',' order by table_name), '')
     from information_schema.role_table_grants
    where table_schema = 'public' and grantee = 'anon' and privilege_type = 'SELECT'),
  'app_config',
  'anon can read only app_config'
);

select is(
  (select count(*)::int from pg_policies
    where schemaname = 'public' and 'anon' = any (roles) and cmd <> 'SELECT'),
  0,
  'no policy lets anon write'
);

select is(
  (select coalesce(string_agg(p.proname, ',' order by p.proname), '')
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute')),
  '',
  'anon cannot call any public function'
);

select is(
  (select coalesce(string_agg(n.nspname || '.' || p.proname, ',' order by p.proname), '')
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname in ('public', 'private') and p.prosecdef
      and not exists (select 1 from unnest(coalesce(p.proconfig, '{}')) c where c like 'search_path=%')),
  '',
  'every SECURITY DEFINER function pins its search_path'
);

select is(
  (select coalesce(string_agg(p.proname, ',' order by p.proname), '')
     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'private' and has_function_privilege('authenticated', p.oid, 'execute')),
  'has_role,is_approved_user,is_ticket_owner,staff_can,verified_participant_count',
  'users can call only the read-only private helpers that RLS policies use'
)
union all
select ok(
  not has_function_privilege('authenticated', 'public.identity_files_due()', 'execute')
  and not has_function_privilege('authenticated', 'public.mark_identity_files_deleted(uuid[])', 'execute'),
  'users cannot call the CNIC purge functions'
);

select ok(
  not has_column_privilege('authenticated', 'public.profiles', 'account_status', 'UPDATE')
  and not has_column_privilege('authenticated', 'public.profiles', 'whatsapp_e164', 'UPDATE')
  and not has_column_privilege('authenticated', 'public.profiles', 'approved_at', 'UPDATE')
  and has_column_privilege('authenticated', 'public.profiles', 'full_name', 'UPDATE'),
  'users can update only name and picture on their profile'
);

select ok(
  not has_column_privilege('authenticated', 'public.identity_submissions', 'cnic_hash', 'SELECT')
  and not has_column_privilege('authenticated', 'public.identity_submissions', 'front_path', 'SELECT')
  and not has_column_privilege('authenticated', 'public.identity_submissions', 'date_of_birth', 'SELECT')
  and not has_table_privilege('authenticated', 'public.identity_submissions', 'INSERT'),
  'users never see CNIC hash, file paths or dates, and cannot insert submissions'
);

select ok(
  not has_table_privilege('authenticated', 'public.participations', 'INSERT')
  and not has_table_privilege('authenticated', 'public.results', 'INSERT')
  and not has_table_privilege('authenticated', 'public.winners', 'INSERT')
  and not has_column_privilege('authenticated', 'public.competitions', 'status', 'UPDATE')
  and not has_column_privilege('authenticated', 'public.competitions', 'is_demo', 'UPDATE'),
  'participations, results, winners and competition status change only through functions'
);

select is(
  (select count(*)::int from pg_policies
    where schemaname = 'storage' and tablename = 'objects'
      and (coalesce(qual, '') || coalesce(with_check, '')) like '%identity-documents%'),
  0,
  'no storage policy opens the identity-documents bucket'
);

select is(
  (select public from storage.buckets where id = 'identity-documents'),
  false,
  'identity-documents bucket is private'
);

select is(
  (select coalesce(string_agg(c.relname, ',' order by c.relname), '')
     from pg_class c join pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'public' and c.relkind = 'v'
      and not coalesce(c.reloptions @> array['security_invoker=true'], false)),
  '',
  'every view in public runs with the caller''s RLS (security_invoker)'
);

select * from finish();
rollback;
