-- Migration: 20261216000002_profiles_hardening
-- The FastAPI admin backend reads profiles.email / active / token_version:
--   * email        -> shown in the web admin user table (auth.users is not readable via PostgREST)
--   * active       -> lets an admin suspend an account without deleting it
--   * token_version-> bumped on logout / suspend so every previously issued
--                    service JWT stops working immediately (the JWT carries "tv")
-- Idempotent: safe to re-run.

-- 1. columns ---------------------------------------------------------------
alter table public.profiles add column if not exists email text;
alter table public.profiles add column if not exists active boolean not null default true;
alter table public.profiles add column if not exists token_version integer not null default 0;

-- 2. backfill email for rows created before this migration -----------------
update public.profiles p
set email = u.email
from auth.users u
where p.id = u.id
  and p.email is null;

-- 3. constraints -----------------------------------------------------------
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_active_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_active_check check (active in (true, false));
  end if;

  if not exists (
    select 1 from pg_constraint
    where conname = 'profiles_token_version_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_token_version_check check (token_version >= 0);
  end if;
end;
$$;

-- 4. keep the signup trigger in sync --------------------------------------
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name, email)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'name', 'Store Manager'),
    new.email
  )
  on conflict (id) do update
    set email = excluded.email;
  return new;
end;
$$;

-- 5. an admin may suspend/reactivate other accounts from the console ------
drop policy if exists "Admins update all profiles" on public.profiles;
create policy "Admins update all profiles" on public.profiles for update to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 6. service_role must be able to read the new columns --------------------
grant select, insert, update, delete on public.profiles to service_role;
