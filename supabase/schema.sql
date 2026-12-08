-- AMAYRA App Supabase Schema
-- Paste & Run this entire script inside Supabase Dashboard -> SQL Editor

-- 1. User Profiles (Custom User ID based login)
create table if not exists public.profiles (
  user_id text primary key,
  display_name text not null,
  bio text default '',
  role_tag text default 'Friend',
  fcm_token text default '',
  is_online boolean default true,
  last_seen timestamptz default now(),
  created_at timestamptz default now()
);

alter table public.profiles add column if not exists fcm_token text default '';

-- 2. Friend Requests & Friendships
create table if not exists public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  sender_id text not null references public.profiles(user_id) on delete cascade,
  receiver_id text not null references public.profiles(user_id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz default now(),
  unique(sender_id, receiver_id)
);

-- 3. Conversations (1-on-1 DMs & Group Chats)
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  name text,
  is_group boolean default false,
  created_by text references public.profiles(user_id),
  created_at timestamptz default now()
);

create table if not exists public.conversation_members (
  conversation_id uuid references public.conversations(id) on delete cascade,
  user_id text references public.profiles(user_id) on delete cascade,
  joined_at timestamptz default now(),
  primary key (conversation_id, user_id)
);

-- 4. Real-time Chat Messages
create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id text not null references public.profiles(user_id) on delete cascade,
  content text not null,
  created_at timestamptz default now()
);

-- 5. Amit & Arya Memories Vault
create table if not exists public.memories (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  caption text default '',
  memory_date date not null default current_date,
  mood_tag text default 'Love',
  created_by text not null,
  is_secret boolean default false,
  created_at timestamptz default now()
);

-- 6. Shared Bucket List
create table if not exists public.bucket_list (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  category text default 'Travel',
  is_done boolean default false,
  added_by text not null,
  created_at timestamptz default now()
);

-- 7. Multiplayer Game Rooms (Ludo, Chess, Tic-Tac-Toe, Couple Quiz)
create table if not exists public.game_rooms (
  room_code text primary key,
  game_type text not null,
  host_id text not null,
  players jsonb not null default '[]'::jsonb,
  state jsonb not null default '{}'::jsonb,
  status text not null default 'waiting',
  updated_at timestamptz default now()
);

-- 8. Mention Notifications (Amit, Arya, Rahul topic alerts)
create table if not exists public.mention_notifications (
  id uuid primary key default gen_random_uuid(),
  target_user text not null,
  sender_id text not null,
  topic text not null,
  message text not null,
  is_read boolean default false,
  created_at timestamptz default now()
);

-- Enable Row Level Security with open access for custom user_id app flow
alter table public.profiles enable row level security;
alter table public.friend_requests enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;
alter table public.memories enable row level security;
alter table public.bucket_list enable row level security;
alter table public.game_rooms enable row level security;
alter table public.mention_notifications enable row level security;

create policy "allow_all_profiles" on public.profiles for all using (true) with check (true);
create policy "allow_all_friend_requests" on public.friend_requests for all using (true) with check (true);
create policy "allow_all_conversations" on public.conversations for all using (true) with check (true);
create policy "allow_all_members" on public.conversation_members for all using (true) with check (true);
create policy "allow_all_messages" on public.messages for all using (true) with check (true);
create policy "allow_all_memories" on public.memories for all using (true) with check (true);
create policy "allow_all_bucket_list" on public.bucket_list for all using (true) with check (true);
create policy "allow_all_game_rooms" on public.game_rooms for all using (true) with check (true);
create policy "allow_all_mention_notifications" on public.mention_notifications for all using (true) with check (true);

-- Enable Realtime for live chat, friends, memories & multiplayer games
alter publication supabase_realtime add table public.messages;
alter publication supabase_realtime add table public.friend_requests;
alter publication supabase_realtime add table public.game_rooms;
alter publication supabase_realtime add table public.memories;
alter publication supabase_realtime add table public.bucket_list;
alter publication supabase_realtime add table public.mention_notifications;
