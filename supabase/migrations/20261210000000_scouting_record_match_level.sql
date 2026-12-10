-- Match level and driver station on match scouting records.
--
-- The app sends these three columns on every push from this version on, so
-- run this on the production project BEFORE shipping a build with it, or
-- every scouting push will fail with an unknown-column error.
--
-- All three are nullable: rows pushed by older app versions leave them null,
-- and the app reads a null comp_level as a qualification match.

alter table public.scouting_records
  add column if not exists comp_level text,
  add column if not exists set_number integer,
  add column if not exists station text;

alter table public.scouting_records
  drop constraint if exists scouting_records_comp_level_check,
  add constraint scouting_records_comp_level_check
    check (comp_level is null or comp_level in ('qm', 'ef', 'qf', 'sf', 'f'));

alter table public.scouting_records
  drop constraint if exists scouting_records_station_check,
  add constraint scouting_records_station_check
    check (station is null or station in
      ('red1', 'red2', 'red3', 'blue1', 'blue2', 'blue3'));
