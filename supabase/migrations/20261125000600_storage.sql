-- Storage buckets and policies.
--
--   avatars             private; owner writes own folder; owner and staff read
--   prize-images        public (no personal data); editors and admins write
--   identity-documents  private; NO policies at all. Uploads only through
--                       one-time signed URLs from the identity-upload Edge
--                       Function, reads only through identity-view (60 s
--                       signed URLs, logged). Users cannot read, list,
--                       replace or delete their CNIC files.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars', 'avatars', false, 2097152, array['image/jpeg', 'image/png', 'image/webp']),
  ('prize-images', 'prize-images', true, 5242880, array['image/jpeg', 'image/png', 'image/webp']),
  ('identity-documents', 'identity-documents', false, 5242880, array['image/jpeg', 'image/png'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- avatars: "<user id>/<file>"
create policy "avatars: owner read" on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatars: owner insert" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatars: owner update" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatars: owner delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "avatars: staff read" on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars'
         and private.staff_can(array['support', 'verification_staff', 'admin']::public.staff_role[]));

-- prize-images: public bucket, so reads need no policy. Editors manage files.
create policy "prize-images: editors insert" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'prize-images'
              and private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "prize-images: editors update" on storage.objects
  for update to authenticated
  using (bucket_id = 'prize-images'
         and private.staff_can(array['editor', 'admin']::public.staff_role[]))
  with check (bucket_id = 'prize-images'
              and private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "prize-images: editors delete" on storage.objects
  for delete to authenticated
  using (bucket_id = 'prize-images'
         and private.staff_can(array['editor', 'admin']::public.staff_role[]));
create policy "prize-images: editors list" on storage.objects
  for select to authenticated
  using (bucket_id = 'prize-images'
         and private.staff_can(array['editor', 'admin']::public.staff_role[]));
