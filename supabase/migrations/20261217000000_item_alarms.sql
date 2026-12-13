-- Per-item alarm: tasks, events and supplements can ring like an alarm
-- (looping, over the lock screen) instead of a plain notification.
-- Idempotent: safe to run more than once.

alter table public.tasks
  add column if not exists alarm boolean not null default false;

alter table public.calendar_events
  add column if not exists alarm boolean not null default false;

alter table public.supplements
  add column if not exists alarm boolean not null default false;
