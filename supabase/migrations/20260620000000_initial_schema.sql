-- Profiles (one row per auth user)
create table profiles (
  id           uuid primary key references auth.users on delete cascade,
  display_name text not null default '',
  bio          text,
  created_at   timestamptz default now()
);

-- Auto-create a profile row when someone signs up
create or replace function handle_new_user()
returns trigger language plpgsql security definer as $$
begin
  insert into profiles (id) values (new.id);
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure handle_new_user();

-- Follows
create table follows (
  follower_id uuid references profiles(id) on delete cascade,
  followed_id uuid references profiles(id) on delete cascade,
  created_at  timestamptz default now(),
  primary key (follower_id, followed_id)
);

-- Week entries (published_at null = draft)
create table week_published (
  id           uuid primary key default gen_random_uuid(),
  user_id      uuid references profiles(id) on delete cascade not null,
  year         int  not null,
  week_number  int  not null,
  title        text not null default '',
  weekly_note  text,
  day_1_title  text, day_1_body text,
  day_2_title  text, day_2_body text,
  day_3_title  text, day_3_body text,
  day_4_title  text, day_4_body text,
  day_5_title  text, day_5_body text,
  day_6_title  text, day_6_body text,
  day_7_title  text, day_7_body text,
  published_at timestamptz,
  updated_at   timestamptz default now(),
  unique (user_id, year, week_number)
);

-- Row-level security
alter table profiles       enable row level security;
alter table follows        enable row level security;
alter table week_published enable row level security;

-- Profiles: anyone can read, only owner can update
create policy "profiles_select" on profiles for select using (true);
create policy "profiles_update" on profiles for update using (auth.uid() = id);

-- Follows: anyone can read, only the follower can insert/delete
create policy "follows_select" on follows for select using (true);
create policy "follows_insert" on follows for insert with check (auth.uid() = follower_id);
create policy "follows_delete" on follows for delete using (auth.uid() = follower_id);

-- Week entries: published ones are public; drafts + writes are owner-only
create policy "weeks_select" on week_published for select
  using (published_at is not null or auth.uid() = user_id);
create policy "weeks_insert" on week_published for insert with check (auth.uid() = user_id);
create policy "weeks_update" on week_published for update using (auth.uid() = user_id);
create policy "weeks_delete" on week_published for delete using (auth.uid() = user_id);
