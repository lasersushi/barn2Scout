-- Match scouting shifts: one scout on one driver station for a run of quals.
-- The app writes these from the Manager tab and pulls them during sync.

create table if not exists public.scout_shifts (
  id uuid primary key default gen_random_uuid(),
  event_key text not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  station text not null
    check (station in ('red1', 'red2', 'red3', 'blue1', 'blue2', 'blue3')),
  first_match integer not null check (first_match >= 1),
  last_match integer not null,
  assigned_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now(),
  check (last_match >= first_match)
);

create index if not exists scout_shifts_event_key_idx
  on public.scout_shifts (event_key);

alter table public.scout_shifts enable row level security;

-- Every signed-in scout can see the shifts, so each phone can show its own
-- and the Manager tab can show everyone's.
drop policy if exists "scout_shifts readable by signed-in users"
  on public.scout_shifts;
create policy "scout_shifts readable by signed-in users"
  on public.scout_shifts for select
  to authenticated
  using (true);

-- Only admins hand out shifts. This assumes the profiles table's role column
-- holds 'admin' or 'super_admin' for mentors; match whatever the pit
-- assignment policies on the live project use.
drop policy if exists "scout_shifts writable by admins" on public.scout_shifts;
create policy "scout_shifts writable by admins"
  on public.scout_shifts for all
  to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role in ('admin', 'super_admin')
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = auth.uid() and p.role in ('admin', 'super_admin')
    )
  );
