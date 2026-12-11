-- Photo ornaments: a public storage bucket for the pictures people hang on the tree.
-- Run once in the Supabase SQL editor. Safe to run again.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('ornament-photos', 'ornament-photos', true, 1048576, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = true, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

-- signed-in people can upload only into their own folder (named after their user id)
drop policy if exists "ornament photos upload own" on storage.objects;
create policy "ornament photos upload own" on storage.objects for insert to authenticated
  with check (bucket_id = 'ornament-photos' and (storage.foldername(name))[1] = auth.uid()::text);

-- and remove their own pictures; admins can remove any
drop policy if exists "ornament photos delete own" on storage.objects;
create policy "ornament photos delete own" on storage.objects for delete to authenticated
  using (bucket_id = 'ornament-photos' and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));
