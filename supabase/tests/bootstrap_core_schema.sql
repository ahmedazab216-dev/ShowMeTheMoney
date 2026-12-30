-- Minimal disposable baseline matching the pre-existing CRM tables required by v1.1 migrations.
-- This fixture is used only by GitHub Actions; it is never deployed to Supabase production.
create schema if not exists private;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  role text not null default 'staff' check (role in ('owner','admin','staff','viewer')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Keep the disposable CI authorization helpers role-aware. The former
-- "select true" stubs made every RLS policy pass and could not detect
-- viewer/staff privilege regressions.
create or replace function private.is_team_member()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid()) and p.is_active
  );
$$;

create or replace function private.has_write_access()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.is_active
      and p.role in ('owner','admin','staff')
  );
$$;

create or replace function private.is_owner_or_admin()
returns boolean
language sql stable security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id = (select auth.uid())
      and p.is_active
      and p.role in ('owner','admin')
  );
$$;

grant usage on schema private to authenticated;
grant execute on function private.is_team_member() to authenticated;
grant execute on function private.has_write_access() to authenticated;
grant execute on function private.is_owner_or_admin() to authenticated;

create table public.buyers (
  id uuid primary key default gen_random_uuid(),
  company_name text not null,
  created_by uuid references public.profiles(id),
  assigned_to uuid references public.profiles(id)
);

create table public.suppliers (
  id uuid primary key default gen_random_uuid(),
  company_name text not null,
  verification_status text not null default 'unverified'
    check (verification_status in ('unverified','under_review','verified','rejected')),
  created_by uuid references public.profiles(id),
  assigned_to uuid references public.profiles(id)
);

create table public.rfqs (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.buyers(id),
  title text not null,
  description text,
  destination_country text not null default 'Tanzania',
  currency text not null default 'USD',
  status text not null default 'draft'
    check (status in ('draft','received','clarifying','sourcing','quoting','negotiation','won','lost','cancelled')),
  created_by uuid references public.profiles(id),
  assigned_to uuid references public.profiles(id)
);

create table public.rfq_items (
  id uuid primary key default gen_random_uuid(),
  rfq_id uuid not null references public.rfqs(id) on delete cascade,
  product_name text not null,
  specifications text,
  quantity numeric,
  unit text,
  target_unit_price numeric
);

create table public.deals (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid references public.buyers(id),
  supplier_id uuid references public.suppliers(id),
  rfq_id uuid references public.rfqs(id),
  created_by uuid references public.profiles(id),
  assigned_to uuid references public.profiles(id)
);

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
