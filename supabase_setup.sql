-- ─────────────────────────────────────────────
-- 1. PROFILES TABLE
-- ─────────────────────────────────────────────
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  role text not null default 'user',
  is_recording boolean default false,
  last_seen timestamptz,
  created_at timestamptz default now()
);

-- ─────────────────────────────────────────────
-- 2. RECORDINGS TABLE
-- ─────────────────────────────────────────────
create table if not exists public.recordings (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade,
  url text not null,
  type text default 'video',
  recorded_at timestamptz default now()
);

-- ─────────────────────────────────────────────
-- 3. ROW LEVEL SECURITY
-- ─────────────────────────────────────────────
alter table public.profiles enable row level security;
alter table public.recordings enable row level security;

-- Drop old policies first
drop policy if exists "Users can view own profile" on public.profiles;
drop policy if exists "Owner can view all profiles" on public.profiles;
drop policy if exists "Users can update own profile" on public.profiles;
drop policy if exists "Allow insert on register" on public.profiles;
drop policy if exists "Users can insert own recordings" on public.recordings;
drop policy if exists "Owner can view all recordings" on public.recordings;
drop policy if exists "Users can view own recordings" on public.recordings;

-- Profiles: simple non-recursive policies
-- Anyone authenticated can read all profiles (owner checks done in app)
create policy "Authenticated users can view profiles"
  on public.profiles for select
  to authenticated
  using (true);

create policy "Users can update own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id);

create policy "Allow insert on register"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

-- Recordings: authenticated users
create policy "Users can insert own recordings"
  on public.recordings for insert
  to authenticated
  with check (auth.uid() = user_id);

create policy "Authenticated can view recordings"
  on public.recordings for select
  to authenticated
  using (true);

-- ─────────────────────────────────────────────
-- 4. REALTIME
-- ─────────────────────────────────────────────
alter publication supabase_realtime add table public.profiles;
alter publication supabase_realtime add table public.recordings;

-- ─────────────────────────────────────────────
-- 5. STORAGE BUCKET
-- ─────────────────────────────────────────────
insert into storage.buckets (id, name, public)
values ('recordings', 'recordings', true)
on conflict do nothing;

-- Storage policy: users can upload to own folder
create policy "Users can upload recordings"
  on storage.objects for insert
  with check (
    bucket_id = 'recordings' and
    auth.uid()::text = (storage.foldername(name))[1]
  );

-- Storage policy: owner can read all
create policy "Public read recordings"
  on storage.objects for select
  using (bucket_id = 'recordings');

-- ─────────────────────────────────────────────
-- 6. STREAM REQUESTS TABLE
-- (Owner → User: request camera/audio control)
-- ─────────────────────────────────────────────
create table if not exists public.stream_requests (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id) on delete cascade,
  target_user_id uuid references public.profiles(id) on delete cascade,
  channel_name text not null,       -- Agora channel
  camera_type text default 'back',  -- 'front' | 'back'
  audio_enabled boolean default true,
  status text default 'pending',    -- 'pending' | 'accepted' | 'rejected' | 'ended'
  created_at timestamptz default now()
);

alter table public.stream_requests enable row level security;

drop policy if exists "Authenticated can read stream requests" on public.stream_requests;
drop policy if exists "Owner can insert stream requests" on public.stream_requests;
drop policy if exists "User can update own stream requests" on public.stream_requests;

create policy "Authenticated can read stream requests"
  on public.stream_requests for select
  to authenticated using (true);

create policy "Owner can insert stream requests"
  on public.stream_requests for insert
  to authenticated
  with check (auth.uid() = owner_id);

create policy "User can update own stream requests"
  on public.stream_requests for update
  to authenticated
  using (auth.uid() = target_user_id or auth.uid() = owner_id);

alter publication supabase_realtime add table public.stream_requests;
