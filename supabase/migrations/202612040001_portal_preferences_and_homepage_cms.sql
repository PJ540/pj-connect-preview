-- PJ CONNECT portal preferences and editable homepage content
-- Review this migration before running it in Supabase. It does not modify existing auth,
-- profiles, user_details, payment, listing, or trigger records.

create table if not exists public.platform_settings (
  id smallint primary key check (id = 1),
  settings jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.user_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  preferences jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.platform_settings enable row level security;
alter table public.user_preferences enable row level security;

-- Homepage content is readable by visitors; only a Super Admin may change it.
drop policy if exists "Public can read platform settings" on public.platform_settings;
create policy "Public can read platform settings"
  on public.platform_settings for select
  to anon, authenticated
  using (true);

drop policy if exists "Super admins manage platform settings" on public.platform_settings;
create policy "Super admins manage platform settings"
  on public.platform_settings for all
  to authenticated
  using (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'super_admin'
    )
  )
  with check (
    exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'super_admin'
    )
  );

-- Each signed-in user can read and change only their own appearance preferences.
drop policy if exists "Users read own preferences" on public.user_preferences;
create policy "Users read own preferences"
  on public.user_preferences for select
  to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Users insert own preferences" on public.user_preferences;
create policy "Users insert own preferences"
  on public.user_preferences for insert
  to authenticated
  with check (user_id = (select auth.uid()));

drop policy if exists "Users update own preferences" on public.user_preferences;
create policy "Users update own preferences"
  on public.user_preferences for update
  to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- Seed the homepage editor with the current default copy. Safe to re-run:
-- an existing administrator-edited row is not overwritten.
insert into public.platform_settings (id, settings)
values (
  1,
  '{"headline":"Find a Site. Share a Site. Earn.","subheadline":"Connect with promising hotspot locations and internet entrepreneurs across Kenya.","notice":"A clear path whether you are finding a site or sharing one."}'::jsonb
)
on conflict (id) do nothing;


-- Explicit API privileges complement RLS; RLS still decides which rows users may access.
grant select on public.platform_settings to anon, authenticated;
grant insert, update on public.platform_settings to authenticated;
grant select, insert, update on public.user_preferences to authenticated;
