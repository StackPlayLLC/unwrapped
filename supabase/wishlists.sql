-- Wish lists: everyone can read them, you can only change your own.
-- Run once in the Supabase SQL editor (safe to run again).
create table if not exists public.wish_lists (
  owner uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  room text not null default 'main',
  season int not null,
  items jsonb not null default '[]'::jsonb check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) <= 8),
  updated_at timestamptz not null default now(),
  primary key (owner, room, season)
);
alter table public.wish_lists enable row level security;
revoke all on public.wish_lists from anon;
grant select, insert, update, delete on public.wish_lists to authenticated;

drop policy if exists "wishes read" on public.wish_lists;
drop policy if exists "wishes add own" on public.wish_lists;
drop policy if exists "wishes change own" on public.wish_lists;
drop policy if exists "wishes remove own" on public.wish_lists;
create policy "wishes read" on public.wish_lists for select to authenticated using (true);
create policy "wishes add own" on public.wish_lists for insert to authenticated with check (owner = auth.uid());
create policy "wishes change own" on public.wish_lists for update to authenticated using (owner = auth.uid()) with check (owner = auth.uid());
create policy "wishes remove own" on public.wish_lists for delete to authenticated using (owner = auth.uid() or public.is_admin());

do $$ begin
  begin alter publication supabase_realtime add table public.wish_lists; exception when others then null; end;
end $$;
