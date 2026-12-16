-- Migration: 20261215000001_admin_role
-- Adds an admin role flag to public.profiles and admin-only read policies so a
-- web admin console can read every user's products and profiles.
-- Idempotent: safe to re-run.

-- 1. role column -----------------------------------------------------------
alter table public.profiles
  add column if not exists role text not null default 'user';

do $$
begin
  if not exists (
    select 1
    from pg_constraint
    where conname = 'profiles_role_check'
      and conrelid = 'public.profiles'::regclass
  ) then
    alter table public.profiles
      add constraint profiles_role_check check (role in ('user', 'admin'));
  end if;
end;
$$;

-- 2. is_admin() helper -----------------------------------------------------
-- security definer + empty search_path so the helper can read profiles without
-- being blocked by RLS recursion or hijacked by a caller-controlled path.
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.role = 'admin'
  );
$$;

-- 3. admin read policies ---------------------------------------------------
drop policy if exists "Admins read all products" on public.products;
create policy "Admins read all products" on public.products for select to authenticated
  using (public.is_admin());

drop policy if exists "Admins read all profiles" on public.profiles;
create policy "Admins read all profiles" on public.profiles for select to authenticated
  using (public.is_admin());
