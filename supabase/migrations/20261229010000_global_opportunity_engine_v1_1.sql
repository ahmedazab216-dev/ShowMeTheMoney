-- Global Opportunity Engine v1.1
create table if not exists public.sourcing_opportunities (
 id uuid primary key default gen_random_uuid(),
 title text not null, description text,
 opportunity_type text not null default 'surplus' check (opportunity_type in ('new_offer','surplus','clearance','auction','liquidation','distressed_stock','other')),
 source_name text, source_url text, source_reference text,
 supplier_id uuid references public.suppliers(id) on delete set null,
 category text, brand text, product_specs jsonb not null default '{}'::jsonb,
 quantity numeric(18,3), unit text,
 condition text check (condition is null or condition in ('new','used','refurbished','mixed','unknown')),
 origin_country text, origin_city text, available_from date, expires_at timestamptz,
 currency text not null default 'USD', unit_price numeric(18,4), total_price numeric(18,2), incoterm text, destination_notes text,
 verification_status text not null default 'unverified' check (verification_status in ('unverified','contacted','evidence_pending','under_review','verified','rejected')),
 opportunity_status text not null default 'discovered' check (opportunity_status in ('discovered','qualified','matching','negotiating','reserved','closed_won','closed_lost','expired','rejected')),
 verification_notes text, evidence_urls text[] not null default '{}',
 created_by uuid references public.profiles(id) on delete set null,
 assigned_to uuid references public.profiles(id) on delete set null,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 constraint sourcing_opportunities_nonnegative_quantity check (quantity is null or quantity >= 0),
 constraint sourcing_opportunities_nonnegative_prices check ((unit_price is null or unit_price >= 0) and (total_price is null or total_price >= 0))
);
create index if not exists sourcing_opportunities_status_idx on public.sourcing_opportunities(opportunity_status,created_at desc);
create index if not exists sourcing_opportunities_category_idx on public.sourcing_opportunities(category);
create index if not exists sourcing_opportunities_supplier_idx on public.sourcing_opportunities(supplier_id);
create index if not exists sourcing_opportunities_origin_idx on public.sourcing_opportunities(origin_country,origin_city);
create index if not exists sourcing_opportunities_expiry_idx on public.sourcing_opportunities(expires_at) where expires_at is not null;
create index if not exists sourcing_opportunities_created_by_idx on public.sourcing_opportunities(created_by);
alter table public.sourcing_opportunities enable row level security;
create policy sourcing_opportunities_team_read on public.sourcing_opportunities for select to authenticated using (private.is_team_member());
create policy sourcing_opportunities_team_insert on public.sourcing_opportunities for insert to authenticated with check (private.has_write_access());
create policy sourcing_opportunities_team_update on public.sourcing_opportunities for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
create policy sourcing_opportunities_owner_delete on public.sourcing_opportunities for delete to authenticated using (private.is_owner_or_admin());
create or replace function public.set_sourcing_opportunities_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end; $$;
create trigger sourcing_opportunities_updated_at before update on public.sourcing_opportunities for each row execute function public.set_sourcing_opportunities_updated_at();
create table if not exists public.opportunity_matches (
 id uuid primary key default gen_random_uuid(),
 opportunity_id uuid not null references public.sourcing_opportunities(id) on delete cascade,
 rfq_id uuid not null references public.rfqs(id) on delete cascade,
 rfq_item_id uuid references public.rfq_items(id) on delete set null,
 match_score numeric(5,2) not null default 0 check (match_score between 0 and 100),
 match_reasons jsonb not null default '[]'::jsonb,
 match_status text not null default 'suggested' check (match_status in ('suggested','reviewed','introduced','declined','converted')),
 reviewed_by uuid references public.profiles(id) on delete set null, reviewed_at timestamptz,
 created_at timestamptz not null default now(),
 unique(opportunity_id,rfq_id,rfq_item_id)
);
create index if not exists opportunity_matches_rfq_idx on public.opportunity_matches(rfq_id,match_score desc);
create index if not exists opportunity_matches_opportunity_idx on public.opportunity_matches(opportunity_id);
alter table public.opportunity_matches enable row level security;
create policy opportunity_matches_team_read on public.opportunity_matches for select to authenticated using (private.is_team_member());
create policy opportunity_matches_team_insert on public.opportunity_matches for insert to authenticated with check (private.has_write_access());
create policy opportunity_matches_team_update on public.opportunity_matches for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
create policy opportunity_matches_owner_delete on public.opportunity_matches for delete to authenticated using (private.is_owner_or_admin());
comment on table public.sourcing_opportunities is 'Global sourcing opportunity and inventory-lot intake linked to existing suppliers and buyer requests.';
comment on table public.opportunity_matches is 'Reviewable suggestions connecting sourcing opportunities to existing buyer RFQs; scores are discovery hints, not verification.';
