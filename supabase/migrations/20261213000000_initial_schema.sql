-- Zynk: initial schema (Phase 1 / MVP).
--
-- Every table belongs to one user (auth.users) and is protected by Row Level
-- Security so each user only sees and changes their own rows. Every table has
-- created_at / updated_at for multi-device sync and is published to Supabase
-- Realtime so Android and Windows stay in sync.
--
-- Run once in the Supabase SQL Editor (or with `supabase db push`).

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

-- Keeps updated_at current on every UPDATE.
create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- MFA gate: MFA is mandatory for every user. Data is only reachable from a
-- session that completed the second step (aal2). Until a user enrolls and
-- verifies a TOTP factor, their session stays at aal1 and sees no rows.
-- Lives in a private schema so it is not exposed through the API.
create schema if not exists private;
grant usage on schema private to authenticated;

create or replace function private.mfa_satisfied()
returns boolean
language sql
stable
set search_path = ''
as $$
  select coalesce((select auth.jwt() ->> 'aal'), 'aal1') = 'aal2';
$$;
revoke all on function private.mfa_satisfied() from public;
grant execute on function private.mfa_satisfied() to authenticated;

-- ---------------------------------------------------------------------------
-- user_profiles: lifestyle settings that drive the adaptive engine.
-- One row per user; the primary key is the auth user id.
-- ---------------------------------------------------------------------------
create table public.user_profiles (
  user_id           uuid primary key default auth.uid()
                      references auth.users (id) on delete cascade,
  wake_time         time,
  sleep_time        time,
  meal_windows      jsonb not null default '[]'::jsonb,
  lifestyle_type    text,
  training_days     int[] not null default '{}'
                      check (training_days <@ array[1, 2, 3, 4, 5, 6, 7]),
  focus_priorities  jsonb not null default '[]'::jsonb,
  notification_tone text not null default 'balanced',
  density_mode      text not null default 'comfortable',
  active_temp_mode  text
                      check (active_temp_mode in ('rest_day', 'focus', 'travel')),
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- tasks: personal to-dos.
-- ---------------------------------------------------------------------------
create table public.tasks (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null default auth.uid()
                      references auth.users (id) on delete cascade,
  title             text not null check (char_length(title) between 1 and 500),
  description       text,
  priority          smallint not null default 2 check (priority between 0 and 3),
  status            text not null default 'pending'
                      check (status in ('pending', 'in_progress', 'done', 'cancelled')),
  due_date          timestamptz,
  scheduled_slot    timestamptz,
  estimated_minutes int check (estimated_minutes > 0),
  recurrence_rule   jsonb,
  tags              text[] not null default '{}',
  subtasks          jsonb not null default '[]'::jsonb,
  completed_at      timestamptz,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);
create index tasks_user_id_idx on public.tasks (user_id);
create index tasks_user_due_idx on public.tasks (user_id, due_date);

-- ---------------------------------------------------------------------------
-- calendar_blocks: time blocks in the general calendar (optionally a task).
-- ---------------------------------------------------------------------------
create table public.calendar_blocks (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null default auth.uid()
                   references auth.users (id) on delete cascade,
  linked_task_id uuid references public.tasks (id) on delete set null,
  title          text not null,
  start_time     timestamptz not null,
  end_time       timestamptz not null,
  category       text,
  is_recurring   boolean not null default false,
  color_tag      text,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  check (end_time > start_time)
);
create index calendar_blocks_user_start_idx on public.calendar_blocks (user_id, start_time);
create index calendar_blocks_linked_task_idx on public.calendar_blocks (linked_task_id);

-- ---------------------------------------------------------------------------
-- supplements: a supplement and its intake rules.
-- anchor_value holds the fixed time ('08:00') or the routine moment
-- ('fasting', 'breakfast', 'pre_workout', 'post_workout', 'bedtime').
-- ---------------------------------------------------------------------------
create table public.supplements (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid not null default auth.uid()
                    references auth.users (id) on delete cascade,
  name            text not null,
  dosage_amount   numeric check (dosage_amount > 0),
  dosage_unit     text,
  format          text,
  anchor_type     text not null default 'fixed_time'
                    check (anchor_type in ('fixed_time', 'routine_event')),
  anchor_value    text,
  schedule_rule   text not null default 'daily'
                    check (schedule_rule in ('daily', 'training_only', 'cycle')),
  stock_remaining numeric check (stock_remaining >= 0),
  notes           text,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create index supplements_user_id_idx on public.supplements (user_id);

-- ---------------------------------------------------------------------------
-- supplement_logs: adherence history for each intake.
-- ---------------------------------------------------------------------------
create table public.supplement_logs (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid()
                  references auth.users (id) on delete cascade,
  supplement_id uuid not null references public.supplements (id) on delete cascade,
  scheduled_at  timestamptz not null,
  taken_at      timestamptz,
  status        text not null
                  check (status in ('taken', 'skipped', 'postponed')),
  notes         text,
  device_origin text check (device_origin in ('android', 'windows')),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index supplement_logs_user_scheduled_idx on public.supplement_logs (user_id, scheduled_at);
create index supplement_logs_supplement_idx on public.supplement_logs (supplement_id);

-- ---------------------------------------------------------------------------
-- calendar_events: one-off events, appointments and milestones.
-- ---------------------------------------------------------------------------
create table public.calendar_events (
  id                uuid primary key default gen_random_uuid(),
  user_id           uuid not null default auth.uid()
                      references auth.users (id) on delete cascade,
  title             text not null,
  start_date        timestamptz not null,
  end_date          timestamptz,
  all_day           boolean not null default false,
  location          text,
  category          text,
  reminders         jsonb not null default '[]'::jsonb,
  linked_checklist  jsonb not null default '[]'::jsonb,
  countdown_enabled boolean not null default false,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  check (end_date is null or end_date >= start_date)
);
create index calendar_events_user_start_idx on public.calendar_events (user_id, start_date);

-- ---------------------------------------------------------------------------
-- adaptive_rules: rules that turn the profile into UI and alert decisions.
-- ---------------------------------------------------------------------------
create table public.adaptive_rules (
  id                  uuid primary key default gen_random_uuid(),
  user_id             uuid not null default auth.uid()
                        references auth.users (id) on delete cascade,
  condition           jsonb not null default '{}'::jsonb,
  target_module       text not null
                        check (target_module in ('dashboard', 'tasks', 'calendar', 'supplements', 'events')),
  layout_weight       int not null default 0,
  reminder_policy     text,
  auto_adjust_enabled boolean not null default true,
  created_at          timestamptz not null default now(),
  updated_at          timestamptz not null default now()
);
create index adaptive_rules_user_id_idx on public.adaptive_rules (user_id);

-- ---------------------------------------------------------------------------
-- updated_at triggers, RLS policies (ownership + MFA) and Realtime, applied to every table.
-- Policies use (select auth.uid()) so Postgres evaluates it once per query.
-- ---------------------------------------------------------------------------
do $$
declare
  t text;
begin
  foreach t in array array[
    'user_profiles', 'tasks', 'calendar_blocks', 'supplements',
    'supplement_logs', 'calendar_events', 'adaptive_rules'
  ]
  loop
    execute format(
      'create trigger set_updated_at before update on public.%I
         for each row execute function public.set_updated_at()', t);

    -- Explicit grants: only signed-in users reach these tables through the
    -- Data API (anon gets nothing). Works whether or not the project grants
    -- API access to new tables automatically.
    execute format('revoke all on public.%I from anon', t);
    execute format(
      'grant select, insert, update, delete on public.%I to authenticated', t);

    execute format('alter table public.%I enable row level security', t);

    execute format(
      'create policy "Users read own rows" on public.%I
         for select to authenticated using ((select auth.uid()) = user_id)', t);
    execute format(
      'create policy "Users insert own rows" on public.%I
         for insert to authenticated with check ((select auth.uid()) = user_id)', t);
    execute format(
      'create policy "Users update own rows" on public.%I
         for update to authenticated
         using ((select auth.uid()) = user_id)
         with check ((select auth.uid()) = user_id)', t);
    execute format(
      'create policy "Users delete own rows" on public.%I
         for delete to authenticated using ((select auth.uid()) = user_id)', t);

    -- Restrictive: combined with AND on top of the ownership policies above.
    execute format(
      'create policy "Require MFA (aal2)" on public.%I
         as restrictive for all to authenticated
         using (private.mfa_satisfied())
         with check (private.mfa_satisfied())', t);

    execute format('alter publication supabase_realtime add table public.%I', t);
  end loop;
end;
$$;
