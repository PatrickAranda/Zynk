-- Zynk: profile details, onboarding answers and profile photos.
--
-- Adds the fields the welcome form fills in (name, birthday, occupation,
-- training, supplements, reminders, task/event kinds, theme) to
-- user_profiles, and a private `avatars` storage bucket where each user can
-- only touch files under their own `<user_id>/` folder, with MFA (aal2)
-- required like every other table.

-- ---------------------------------------------------------------------------
-- user_profiles: new columns
-- ---------------------------------------------------------------------------
alter table public.user_profiles
  add column full_name               text
                                       check (char_length(full_name) <= 120),
  add column birth_date              date
                                       check (birth_date >= '1900-01-01'),
  add column avatar_path             text
                                       check (avatar_path is null
                                              or avatar_path like user_id::text || '/%'),
  add column occupation              text
                                       check (occupation in ('student', 'worker', 'student_worker', 'other')),
  add column trains                  boolean not null default false,
  add column sports                  text[] not null default '{}'
                                       check (cardinality(sports) <= 30),
  add column takes_supplements       boolean not null default false,
  add column reminders_enabled       boolean not null default true,
  add column task_kinds              text[] not null default '{}'
                                       check (task_kinds <@ array['one_off', 'recurring', 'habit', 'project']),
  add column event_kinds             text[] not null default '{}'
                                       check (event_kinds <@ array['birthday', 'medical', 'exam', 'meeting',
                                                                   'deadline', 'travel', 'social', 'bills']),
  add column theme_mode              text
                                       check (theme_mode in ('system', 'light', 'dark')),
  add column theme_palette           text
                                       check (theme_palette in ('indigo', 'ocean', 'emerald', 'sunset',
                                                                'rose', 'lavender', 'graphite')),
  add column onboarding_completed_at timestamptz;

-- Values the app writes to existing columns.
alter table public.user_profiles
  add constraint user_profiles_lifestyle_type_check
    check (lifestyle_type in ('morning', 'full_day', 'afternoon', 'shifts', 'flexible')),
  add constraint user_profiles_notification_tone_check
    check (notification_tone in ('gentle', 'balanced', 'firm')),
  add constraint user_profiles_density_mode_check
    check (density_mode in ('comfortable', 'compact'));

-- ---------------------------------------------------------------------------
-- Storage: private bucket for profile photos (PNG/JPEG/WebP, max 2 MB).
-- Path convention: avatars/<user_id>/avatar-<timestamp>.png
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152,
        array['image/png', 'image/jpeg', 'image/webp'])
on conflict (id) do nothing;

create policy "Users read own avatars" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );

create policy "Users upload own avatars" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );

create policy "Users update own avatars" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );

create policy "Users delete own avatars" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and private.mfa_satisfied()
  );
