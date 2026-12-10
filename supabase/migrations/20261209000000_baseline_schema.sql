-- Baseline schema: the tables, functions and access rules the app relies on.
--
-- The real Supabase project was built by hand in its dashboard, so until now
-- nothing in this repo described it. This file rebuilds it from what the app
-- reads and writes (lib/data/repositories/sync_repository.dart,
-- assignment_repository.dart, lib/features/auth/cubit/auth_cubit.dart and the
-- models in lib/data/models/). It was not checked against the live project.
--
-- The whole file sits inside one guard. It runs only on a database with no
-- `profiles` table, such as a fresh `supabase start` or a new project. On the
-- real project `profiles` already exists, so this file changes nothing there.
-- To make the repo match production exactly, run `supabase db pull` against
-- the real project and compare its output with this file.
--
-- Access rules, in short:
--   - Any signed-in account can read scouting, pit scouting, assignments and
--     profiles.
--   - Scouts write only rows stamped with their own account.
--   - Deleting a record goes through delete_scouting_record /
--     delete_pit_record: the record's owner or an admin may delete it.
--   - Picklists and pit assignments are for admins only. "Admin" means
--     profiles.role is 'admin' or 'super_admin'.
--   - New accounts start as 'scout'. Change a role in the dashboard.

do $guard$
begin
  if to_regclass('public.profiles') is not null then
    raise notice 'profiles exists: skipping baseline schema';
    return;
  end if;

  -- ── profiles: one row per account, created on sign-up ─────────────────────
  create table public.profiles (
    id           uuid primary key references auth.users (id) on delete cascade,
    email        text not null default '',
    display_name text,
    role         text not null default 'scout'
                 check (role in ('scout', 'admin', 'super_admin'))
  );
  alter table public.profiles enable row level security;
  create policy "signed-in users read profiles"
    on public.profiles for select to authenticated using (true);
  -- No insert/update policy: rows come from the sign-up trigger, and roles
  -- are changed in the dashboard, so nobody can promote themselves.

  create function public.handle_new_user()
  returns trigger
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  begin
    insert into public.profiles (id, email, display_name)
    values (
      new.id,
      coalesce(new.email, ''),
      split_part(coalesce(new.email, ''), '@', 1)
    )
    on conflict (id) do nothing;
    return new;
  end;
  $fn$;

  create trigger on_auth_user_created
    after insert on auth.users
    for each row execute function public.handle_new_user();

  -- Role checks used by the policies and functions below. security definer so
  -- they can read profiles without tripping its own policies.
  create function public.is_admin()
  returns boolean
  language sql
  stable
  security definer
  set search_path = public
  as $fn$
    select exists (
      select 1 from public.profiles
      where id = auth.uid() and role in ('admin', 'super_admin')
    );
  $fn$;

  create function public.is_super_admin()
  returns boolean
  language sql
  stable
  security definer
  set search_path = public
  as $fn$
    select exists (
      select 1 from public.profiles
      where id = auth.uid() and role = 'super_admin'
    );
  $fn$;

  -- ── scouting_records: match scouting ─────────────────────────────────────
  create table public.scouting_records (
    id           uuid primary key,
    user_id      uuid references auth.users (id) on delete set null,
    team_number  integer not null,
    match_number integer not null,
    event_key    text not null,
    scouter_name text not null default '',
    "timestamp"  timestamptz not null default now(),
    auto_data    jsonb not null default '{}',
    teleop_data  jsonb not null default '{}',
    endgame_data jsonb not null default '{}',
    notes        text not null default ''
  );
  create index scouting_records_event_idx on public.scouting_records (event_key);
  create index scouting_records_team_idx on public.scouting_records (team_number);

  alter table public.scouting_records enable row level security;
  create policy "signed-in users read match scouting"
    on public.scouting_records for select to authenticated using (true);
  create policy "scouts add their own match scouting"
    on public.scouting_records for insert to authenticated
    with check (user_id = auth.uid());
  -- Push is an upsert, so a scout must also be able to update rows they own.
  create policy "scouts update their own match scouting"
    on public.scouting_records for update to authenticated
    using (user_id = auth.uid()) with check (user_id = auth.uid());

  -- ── pit_scouting_records: pit scouting ───────────────────────────────────
  create table public.pit_scouting_records (
    id           uuid primary key,
    user_id      uuid references auth.users (id) on delete set null,
    team_number  integer not null,
    event_key    text not null,
    scouter_name text not null default '',
    "timestamp"  timestamptz not null default now(),
    pit_data     jsonb not null default '{}',
    notes        text not null default ''
  );
  create index pit_scouting_records_event_idx on public.pit_scouting_records (event_key);
  create index pit_scouting_records_team_idx on public.pit_scouting_records (team_number);

  alter table public.pit_scouting_records enable row level security;
  create policy "signed-in users read pit scouting"
    on public.pit_scouting_records for select to authenticated using (true);
  create policy "scouts add their own pit scouting"
    on public.pit_scouting_records for insert to authenticated
    with check (user_id = auth.uid());
  create policy "scouts update their own pit scouting"
    on public.pit_scouting_records for update to authenticated
    using (user_id = auth.uid()) with check (user_id = auth.uid());

  -- ── picklists: admin only (SyncRepository.sync skips them for scouts) ─────
  create table public.picklists (
    id         text primary key,
    name       text not null,
    picks      jsonb not null default '[]',
    vetoes     jsonb not null default '[]',
    updated_at timestamptz not null default now()
  );
  alter table public.picklists enable row level security;
  create policy "admins manage picklists"
    on public.picklists for all to authenticated
    using (public.is_admin()) with check (public.is_admin());

  -- ── pit_assignments: which scout covers which team's pit ─────────────────
  create table public.pit_assignments (
    event_key   text not null,
    team_number integer not null,
    user_id     uuid not null references auth.users (id) on delete cascade,
    assigned_by uuid references auth.users (id) on delete set null,
    updated_at  timestamptz not null default now(),
    primary key (event_key, team_number)
  );
  alter table public.pit_assignments enable row level security;
  create policy "signed-in users read pit assignments"
    on public.pit_assignments for select to authenticated using (true);
  create policy "admins manage pit assignments"
    on public.pit_assignments for all to authenticated
    using (public.is_admin()) with check (public.is_admin());

  -- ── Functions the app calls ──────────────────────────────────────────────

  -- SyncRepository.deleteRecord. The record's owner or an admin may delete.
  create function public.delete_scouting_record(record_id uuid)
  returns void
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  begin
    delete from public.scouting_records
    where id = record_id
      and (user_id = auth.uid() or public.is_admin());
    if not found and exists (
      select 1 from public.scouting_records where id = record_id
    ) then
      raise exception 'Not allowed to delete this record'
        using errcode = '42501';
    end if;
  end;
  $fn$;

  -- SyncRepository.deletePitRecord. Same rule as above.
  create function public.delete_pit_record(record_id uuid)
  returns void
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  begin
    delete from public.pit_scouting_records
    where id = record_id
      and (user_id = auth.uid() or public.is_admin());
    if not found and exists (
      select 1 from public.pit_scouting_records where id = record_id
    ) then
      raise exception 'Not allowed to delete this record'
        using errcode = '42501';
    end if;
  end;
  $fn$;

  -- AuthCubit.deleteAccount: deletes the signed-in account.
  create function public.delete_user()
  returns void
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  begin
    if auth.uid() is null then
      raise exception 'Not signed in' using errcode = '42501';
    end if;
    delete from auth.users where id = auth.uid();
  end;
  $fn$;

  -- AuthCubit.deleteUserByEmail: super admins only.
  create function public.delete_user_by_email(target_email text)
  returns void
  language plpgsql
  security definer
  set search_path = public
  as $fn$
  begin
    if not public.is_super_admin() then
      raise exception 'Only super admins can delete accounts'
        using errcode = '42501';
    end if;
    delete from auth.users where lower(email) = lower(trim(target_email));
    if not found then
      raise exception 'No account with that email' using errcode = 'P0002';
    end if;
  end;
  $fn$;

  -- Signed-in users only; nobody calls these without an account.
  revoke execute on function public.delete_scouting_record(uuid) from public, anon;
  revoke execute on function public.delete_pit_record(uuid) from public, anon;
  revoke execute on function public.delete_user() from public, anon;
  revoke execute on function public.delete_user_by_email(text) from public, anon;
  grant execute on function public.delete_scouting_record(uuid) to authenticated;
  grant execute on function public.delete_pit_record(uuid) to authenticated;
  grant execute on function public.delete_user() to authenticated;
  grant execute on function public.delete_user_by_email(text) to authenticated;
end;
$guard$;
