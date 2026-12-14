-- Zynk: class / gym attendance (streaks), paused routines, paused recurring
-- tasks and richer supplement doses.
-- Idempotent: safe to run more than once (SQL Editor, then the GitHub
-- integration on merge).

-- ---------------------------------------------------------------------------
-- attendance_logs: "I went" / "I didn't go" per class or training day.
-- The id is derived on the device from (kind, item_key, day), so marking the
-- same session on Android and Windows updates one row.
-- ---------------------------------------------------------------------------
create table if not exists public.attendance_logs (
  id          uuid primary key,
  user_id     uuid not null default auth.uid()
                references auth.users (id) on delete cascade,
  kind        text not null check (kind in ('class', 'training')),
  -- '<weekday>:<start minutes>' for a class, 'gym' for training.
  item_key    text not null check (char_length(item_key) between 1 and 40),
  day         date not null,
  attended    boolean not null,
  label       text check (char_length(label) <= 200),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  unique (user_id, kind, item_key, day)
);

create index if not exists attendance_logs_user_day_idx
  on public.attendance_logs (user_id, day);

drop trigger if exists set_updated_at on public.attendance_logs;
create trigger set_updated_at before update on public.attendance_logs
  for each row execute function public.set_updated_at();

revoke all on public.attendance_logs from anon;
grant select, insert, update, delete on public.attendance_logs to authenticated;

alter table public.attendance_logs enable row level security;

drop policy if exists "Users read own rows" on public.attendance_logs;
create policy "Users read own rows" on public.attendance_logs
  for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists "Users insert own rows" on public.attendance_logs;
create policy "Users insert own rows" on public.attendance_logs
  for insert to authenticated with check ((select auth.uid()) = user_id);
drop policy if exists "Users update own rows" on public.attendance_logs;
create policy "Users update own rows" on public.attendance_logs
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
drop policy if exists "Users delete own rows" on public.attendance_logs;
create policy "Users delete own rows" on public.attendance_logs
  for delete to authenticated using ((select auth.uid()) = user_id);

drop policy if exists "Require MFA (aal2)" on public.attendance_logs;
create policy "Require MFA (aal2)" on public.attendance_logs
  as restrictive for all to authenticated
  using (private.mfa_satisfied())
  with check (private.mfa_satisfied());

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'attendance_logs'
  ) then
    alter publication supabase_realtime add table public.attendance_logs;
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Paused routines (Settings -> Rutinas diarias).
-- ---------------------------------------------------------------------------
alter table public.user_profiles
  add column if not exists paused_routines text[] not null default '{}'
    check (paused_routines <@ array['classes', 'training', 'work']::text[]);

alter table public.tasks
  add column if not exists paused boolean not null default false;

-- ---------------------------------------------------------------------------
-- Supplements and medication: strength of one unit ("15 g", "500 mg") and an
-- optional end of treatment.
-- ---------------------------------------------------------------------------
alter table public.supplements
  add column if not exists strength text check (char_length(strength) <= 40),
  add column if not exists ends_on  date;
