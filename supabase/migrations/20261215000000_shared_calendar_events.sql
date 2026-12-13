-- Phone calendar events mirrored to the user's account so their other
-- devices (e.g. Windows) can show them without connecting each calendar
-- provider separately. Android replaces its own rows on every refresh:
-- upsert the current window with a new synced_at, then delete older rows.

create table public.shared_calendar_events (
  id             uuid primary key default gen_random_uuid(),
  user_id        uuid not null default auth.uid()
                   references auth.users (id) on delete cascade,
  -- Random per-install id of the device that uploaded the event.
  device_id      text not null check (char_length(device_id) between 8 and 64),
  device_label   text check (char_length(device_label) <= 80),
  external_id    text not null check (char_length(external_id) <= 512),
  title          text not null check (char_length(title) <= 1000),
  start_at       timestamptz not null,
  end_at         timestamptz not null,
  all_day        boolean not null default false,
  location       text check (char_length(location) <= 1000),
  calendar_name  text check (char_length(calendar_name) <= 200),
  color          text check (color ~ '^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$'),
  synced_at      timestamptz not null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  unique (user_id, device_id, external_id)
);

create index shared_calendar_events_user_start_idx
  on public.shared_calendar_events (user_id, start_at);

create trigger set_updated_at before update on public.shared_calendar_events
  for each row execute function public.set_updated_at();

revoke all on public.shared_calendar_events from anon;
grant select, insert, update, delete on public.shared_calendar_events to authenticated;

alter table public.shared_calendar_events enable row level security;

create policy "Users read own rows" on public.shared_calendar_events
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Users insert own rows" on public.shared_calendar_events
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Users update own rows" on public.shared_calendar_events
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Users delete own rows" on public.shared_calendar_events
  for delete to authenticated using ((select auth.uid()) = user_id);

create policy "Require MFA (aal2)" on public.shared_calendar_events
  as restrictive for all to authenticated
  using (private.mfa_satisfied())
  with check (private.mfa_satisfied());

alter publication supabase_realtime add table public.shared_calendar_events;
