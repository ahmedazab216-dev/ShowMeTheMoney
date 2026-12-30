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
  deal_number bigint not null unique,
  buyer_id uuid not null references public.buyers(id),
  supplier_id uuid references public.suppliers(id),
  rfq_id uuid references public.rfqs(id),
  title text not null,
  status text not null default 'matching'
    check (status in ('matching','introduced','negotiation','awaiting_confirmation','won','in_progress','completed','lost','cancelled')),
  deal_currency text not null default 'USD',
  deal_value numeric,
  confirmed_at timestamptz,
  completed_at timestamptz,
  notes text,
  created_by uuid references public.profiles(id),
  assigned_to uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.commission_terms (
  id uuid primary key default gen_random_uuid(),
  deal_id uuid not null unique references public.deals(id) on delete cascade,
  basis text not null default 'percentage'
    check (basis in ('percentage','fixed','tiered','other')),
  rate numeric,
  fixed_amount numeric,
  currency text not null default 'USD',
  trigger_event text not null default 'completed'
    check (trigger_event in ('order_confirmed','deposit_paid','shipped','delivered','completed','buyer_paid')),
  written_agreement_url text,
  agreed_by_buyer boolean not null default false,
  agreed_by_supplier boolean not null default false,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  trigger_occurred_at timestamptz,
  trigger_evidence_url text
);

create table public.commissions (
  id uuid primary key default gen_random_uuid(),
  deal_id uuid not null references public.deals(id) on delete restrict,
  commission_terms_id uuid references public.commission_terms(id) on delete set null,
  expected_amount numeric,
  currency text not null default 'USD',
  status text not null default 'not_due'
    check (status in ('not_due','due','invoiced','partially_paid','paid','waived','disputed')),
  due_at timestamptz,
  invoiced_at timestamptz,
  paid_at timestamptz,
  amount_received numeric not null default 0,
  payment_reference text,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- Mirror the production commission evidence guard in the disposable baseline.
create or replace function private.enforce_commission_due()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  terms record;
begin
  if new.status in ('due','invoiced','partially_paid','paid') then
    if new.commission_terms_id is null then
      raise exception 'Commission cannot be due or paid without linked commission terms.';
    end if;

    select ct.deal_id, ct.agreed_by_buyer, ct.agreed_by_supplier,
           ct.written_agreement_url, ct.trigger_occurred_at, ct.trigger_evidence_url
      into terms
      from public.commission_terms ct
     where ct.id = new.commission_terms_id;

    if not found or terms.deal_id <> new.deal_id then
      raise exception 'Commission terms must exist and belong to the same deal.';
    end if;

    if terms.agreed_by_buyer is not true or terms.agreed_by_supplier is not true then
      raise exception 'Both buyer and supplier must have documented agreement before commission becomes due.';
    end if;

    if nullif(btrim(terms.written_agreement_url), '') is null then
      raise exception 'A written commission agreement must be recorded before commission becomes due.';
    end if;

    if terms.trigger_occurred_at is null
       or nullif(btrim(terms.trigger_evidence_url), '') is null then
      raise exception 'The agreed trigger event and its evidence must be recorded before commission becomes due.';
    end if;
  end if;

  return new;
end;
$function$;

create trigger enforce_commission_due
before insert or update of status, deal_id, commission_terms_id
on public.commissions
for each row execute function private.enforce_commission_due();
