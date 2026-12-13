-- Zynk: tasks, events and supplements/medication with attachments,
-- reminders, and richer profile answers (training plan, gym, classes,
-- evaluations and exact work hours).
--
-- Safe to run twice (e.g. pasted in the SQL Editor to test a branch, then
-- applied again by the GitHub integration on merge).
--
-- Every new column lives on tables that already have RLS (owner + aal2) and
-- Realtime from the initial migration. The new `attachments` bucket follows
-- the same rules as `avatars`: private, one folder per user, MFA required.

-- ---------------------------------------------------------------------------
-- Shared look of an item: icon (catalog key or `emoji:<char>`), color
-- (#AARRGGBB) and an optional photo in the `attachments` bucket.
-- ---------------------------------------------------------------------------
alter table public.tasks
  add column if not exists icon          text check (char_length(icon) <= 40),
  add column if not exists color         text check (color ~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'),
  add column if not exists photo_path    text check (photo_path is null
                                       or photo_path like user_id::text || '/%'),
  -- false: due_date is a calendar date stored as UTC midnight.
  add column if not exists has_due_time  boolean not null default false,
  add column if not exists remind        boolean not null default true;

alter table public.tasks
  drop constraint if exists tasks_description_length,
  add constraint tasks_description_length check (char_length(description) <= 5000);

alter table public.calendar_events
  add column if not exists notes         text check (char_length(notes) <= 5000),
  add column if not exists icon          text check (char_length(icon) <= 40),
  add column if not exists color         text check (color ~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'),
  add column if not exists photo_path    text check (photo_path is null
                                       or photo_path like user_id::text || '/%');

alter table public.calendar_events
  drop constraint if exists calendar_events_title_length,
  add constraint calendar_events_title_length check (char_length(title) between 1 and 500);

-- Supplements and medication share the table; `kind` tells them apart.
-- dose_times: 'HH:MM' list used when anchor_type = 'fixed_time'.
-- active_days: ISO weekdays used when schedule_rule = 'weekdays'.
alter table public.supplements
  add column if not exists kind          text not null default 'supplement'
                             check (kind in ('supplement', 'medication')),
  add column if not exists icon          text check (char_length(icon) <= 40),
  add column if not exists color         text check (color ~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'),
  add column if not exists photo_path    text check (photo_path is null
                                       or photo_path like user_id::text || '/%'),
  add column if not exists dose_times    text[] not null default '{}'
                             check (cardinality(dose_times) <= 12),
  add column if not exists active_days   int[] not null default '{}'
                             check (active_days <@ array[1, 2, 3, 4, 5, 6, 7]),
  add column if not exists archived      boolean not null default false;

alter table public.supplements
  drop constraint if exists supplements_schedule_rule_check,
  add constraint supplements_schedule_rule_check
    check (schedule_rule in ('daily', 'training_only', 'rest_only', 'weekdays', 'cycle')),
  drop constraint if exists supplements_name_length,
  add constraint supplements_name_length check (char_length(name) between 1 and 200),
  drop constraint if exists supplements_notes_length,
  add constraint supplements_notes_length check (char_length(notes) <= 5000);

-- One log per dose: a second device marking the same dose updates it.
alter table public.supplement_logs
  drop constraint if exists supplement_logs_dose_unique,
  add constraint supplement_logs_dose_unique unique (supplement_id, scheduled_at);

-- ---------------------------------------------------------------------------
-- user_profiles: training plan, gym, study and work schedule
-- ---------------------------------------------------------------------------
-- training_plan:  {"1": "Pecho", "3": "Piernas"} (ISO weekday -> routine)
-- gym:            {"name", "address", "place_id", "lat", "lng"}
-- class_schedule: [{"weekday": 1, "start": "08:30", "end": "10:00", "subject": "Cálculo"}]
-- evaluations:    [{"id", "title", "subject", "date": "2026-12-20", "time": "10:00"}]
-- work_hours:     [{"weekday": 1, "start": "09:00", "end": "18:00"}]
alter table public.user_profiles
  add column if not exists training_plan          jsonb not null default '{}'::jsonb,
  add column if not exists training_time          time,
  add column if not exists gym                    jsonb,
  add column if not exists class_schedule         jsonb not null default '[]'::jsonb,
  add column if not exists evaluations            jsonb not null default '[]'::jsonb,
  add column if not exists work_hours             jsonb not null default '[]'::jsonb,
  add column if not exists checklist_notification boolean not null default true;

alter table public.user_profiles
  drop constraint if exists user_profiles_training_plan_object,
  add constraint user_profiles_training_plan_object check (jsonb_typeof(training_plan) = 'object'),
  drop constraint if exists user_profiles_class_schedule_array,
  add constraint user_profiles_class_schedule_array check (jsonb_typeof(class_schedule) = 'array'
                                                           and jsonb_array_length(class_schedule) <= 80),
  drop constraint if exists user_profiles_evaluations_array,
  add constraint user_profiles_evaluations_array check (jsonb_typeof(evaluations) = 'array'
                                                        and jsonb_array_length(evaluations) <= 200),
  drop constraint if exists user_profiles_work_hours_array,
  add constraint user_profiles_work_hours_array check (jsonb_typeof(work_hours) = 'array'
                                                       and jsonb_array_length(work_hours) <= 30),
  drop constraint if exists user_profiles_gym_object,
  add constraint user_profiles_gym_object check (gym is null or jsonb_typeof(gym) = 'object');

-- ---------------------------------------------------------------------------
-- Storage: private bucket for photos attached to tasks, events and
-- supplements (PNG/JPEG/WebP, max 5 MB). Path: attachments/<user_id>/<id>.png
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('attachments', 'attachments', false, 5242880,
        array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "Users read own attachments" on storage.objects;
create policy "Users read own attachments" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );

drop policy if exists "Users upload own attachments" on storage.objects;
create policy "Users upload own attachments" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );

drop policy if exists "Users update own attachments" on storage.objects;
create policy "Users update own attachments" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  )
  with check (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );

drop policy if exists "Users delete own attachments" on storage.objects;
create policy "Users delete own attachments" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'attachments'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );
