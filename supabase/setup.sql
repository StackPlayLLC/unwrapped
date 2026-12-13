-- Unwrapped: database setup
-- Run this once in Supabase: SQL Editor -> New query -> paste -> Run.
-- Safe to run again; it skips things that already exist.

-- ---------- Players ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  discord_id text,
  name text not null default 'Elf',
  avatar_url text,
  character jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.profiles enable row level security;

create table if not exists public.admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
alter table public.admins enable row level security;

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;

-- Gifts unlock Dec 23, 7:00 PM Eastern of each season's year
create or replace function public.unlock_at(season int) returns timestamptz
language sql stable as $$
  select make_timestamptz(season, 12, 23, 19, 0, 0, 'America/New_York');
$$;

-- Create a profile from the Discord account on first sign-in
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, discord_id, name, avatar_url)
  values (
    new.id,
    new.raw_user_meta_data->>'provider_id',
    left(coalesce(
      new.raw_user_meta_data->'custom_claims'->>'global_name',
      new.raw_user_meta_data->>'full_name',
      new.raw_user_meta_data->>'name',
      'Elf'), 32),
    new.raw_user_meta_data->>'avatar_url')
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Tree ornaments ----------
create table if not exists public.ornaments (
  id uuid primary key default gen_random_uuid(),
  room text not null default 'main',
  season int not null,
  owner uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  kind text not null,
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.ornaments enable row level security;

-- ---------- Gifts ----------
create table if not exists public.gifts (
  id uuid primary key default gen_random_uuid(),
  room text not null default 'main',
  season int not null,
  from_user uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  to_user uuid not null references public.profiles(id) on delete cascade,
  gift_type text not null default 'digital' check (gift_type in ('digital', 'real', 'thanks')),
  wrap jsonb not null default '{}'::jsonb,
  hint text check (char_length(hint) <= 140),
  status text check (status in ('on_the_way', 'delivered', 'handed_over')),
  pos jsonb,
  opened_at timestamptz,
  created_at timestamptz not null default now()
);
alter table public.gifts enable row level security;

-- What's inside: only the sender, or the recipient after unlock, can read it
create table if not exists public.gift_contents (
  gift_id uuid primary key references public.gifts(id) on delete cascade,
  message text check (char_length(message) <= 2000),
  link text,
  code text,
  media_path text
);
alter table public.gift_contents enable row level security;

create or replace function public.open_gift(gid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.gifts set opened_at = coalesce(opened_at, now())
  where id = gid and to_user = auth.uid() and now() >= public.unlock_at(season);
end $$;

-- ---------- Stockings ----------
create table if not exists public.stocking_notes (
  id uuid primary key default gen_random_uuid(),
  room text not null default 'main',
  season int not null,
  from_user uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  to_user uuid not null references public.profiles(id) on delete cascade,
  body text check (char_length(body) <= 300),
  sticker text,
  created_at timestamptz not null default now()
);
alter table public.stocking_notes enable row level security;

-- ---------- Access rules ----------
do $$
declare t text;
begin
  foreach t in array array['profiles','admins','ornaments','gifts','gift_contents','stocking_notes'] loop
    execute format('revoke all on public.%I from anon', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.unlock_at(int) to authenticated;
grant execute on function public.open_gift(uuid) to authenticated;

drop policy if exists "profiles read" on public.profiles;
drop policy if exists "profiles insert own" on public.profiles;
drop policy if exists "profiles update own" on public.profiles;
create policy "profiles read" on public.profiles for select to authenticated using (true);
create policy "profiles insert own" on public.profiles for insert to authenticated with check (id = auth.uid());
create policy "profiles update own" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "admins read own" on public.admins;
create policy "admins read own" on public.admins for select to authenticated using (user_id = auth.uid());

drop policy if exists "ornaments read" on public.ornaments;
drop policy if exists "ornaments add own" on public.ornaments;
drop policy if exists "ornaments change own" on public.ornaments;
drop policy if exists "ornaments remove own" on public.ornaments;
create policy "ornaments read" on public.ornaments for select to authenticated using (true);
create policy "ornaments add own" on public.ornaments for insert to authenticated with check (owner = auth.uid());
create policy "ornaments change own" on public.ornaments for update to authenticated using (owner = auth.uid() or public.is_admin());
create policy "ornaments remove own" on public.ornaments for delete to authenticated using (owner = auth.uid() or public.is_admin());

drop policy if exists "gifts read" on public.gifts;
drop policy if exists "gifts add own" on public.gifts;
drop policy if exists "gifts change own" on public.gifts;
drop policy if exists "gifts remove own" on public.gifts;
create policy "gifts read" on public.gifts for select to authenticated using (true);
create policy "gifts add own" on public.gifts for insert to authenticated with check (from_user = auth.uid() and to_user <> auth.uid());
create policy "gifts change own" on public.gifts for update to authenticated using (from_user = auth.uid() or public.is_admin());
create policy "gifts remove own" on public.gifts for delete to authenticated using (from_user = auth.uid() or public.is_admin());

drop policy if exists "contents read" on public.gift_contents;
drop policy if exists "contents add" on public.gift_contents;
drop policy if exists "contents change" on public.gift_contents;
create policy "contents read" on public.gift_contents for select to authenticated using (
  exists (select 1 from public.gifts g where g.id = gift_id and (
    g.from_user = auth.uid() or (g.to_user = auth.uid() and now() >= public.unlock_at(g.season)))));
create policy "contents add" on public.gift_contents for insert to authenticated with check (
  exists (select 1 from public.gifts g where g.id = gift_id and g.from_user = auth.uid()));
create policy "contents change" on public.gift_contents for update to authenticated using (
  exists (select 1 from public.gifts g where g.id = gift_id and g.from_user = auth.uid()));

drop policy if exists "notes read" on public.stocking_notes;
drop policy if exists "notes add" on public.stocking_notes;
drop policy if exists "notes remove" on public.stocking_notes;
create policy "notes read" on public.stocking_notes for select to authenticated using (
  from_user = auth.uid() or to_user = auth.uid() or public.is_admin());
create policy "notes add" on public.stocking_notes for insert to authenticated with check (from_user = auth.uid());
create policy "notes remove" on public.stocking_notes for delete to authenticated using (
  from_user = auth.uid() or public.is_admin());

-- ---------- Live updates for the tree ----------
do $$
begin
  begin alter publication supabase_realtime add table public.ornaments; exception when others then null; end;
  begin alter publication supabase_realtime add table public.gifts; exception when others then null; end;
  begin alter publication supabase_realtime add table public.profiles; exception when others then null; end;
  begin alter publication supabase_realtime add table public.stocking_notes; exception when others then null; end;
end $$;

-- ---------- Wish lists (same as supabase/wishlists.sql) ----------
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
