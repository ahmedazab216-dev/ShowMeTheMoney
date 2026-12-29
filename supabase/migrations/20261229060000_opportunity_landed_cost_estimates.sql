create table if not exists public.opportunity_cost_estimates (
 id uuid primary key default gen_random_uuid(),
 opportunity_id uuid not null references public.sourcing_opportunities(id) on delete cascade,
 scenario_name text not null default 'Base estimate',
 currency text not null,
 quantity_in_scope numeric not null check(quantity_in_scope>0),
 goods_cost numeric not null default 0 check(goods_cost>=0),
 origin_inland_transport numeric not null default 0 check(origin_inland_transport>=0),
 export_handling numeric not null default 0 check(export_handling>=0),
 international_freight numeric not null default 0 check(international_freight>=0),
 insurance_cost numeric not null default 0 check(insurance_cost>=0),
 import_duty numeric not null default 0 check(import_duty>=0),
 import_tax numeric not null default 0 check(import_tax>=0),
 destination_handling numeric not null default 0 check(destination_handling>=0),
 local_delivery numeric not null default 0 check(local_delivery>=0),
 other_costs numeric not null default 0 check(other_costs>=0),
 estimated_landed_total numeric generated always as (
 goods_cost+origin_inland_transport+export_handling+international_freight+insurance_cost+import_duty+import_tax+destination_handling+local_delivery+other_costs
 ) stored,
 estimated_landed_per_unit numeric generated always as (
 (goods_cost+origin_inland_transport+export_handling+international_freight+insurance_cost+import_duty+import_tax+destination_handling+local_delivery+other_costs)/quantity_in_scope
 ) stored,
 estimate_source text,
 source_quote_url text,
 confidence text not null default 'low' check(confidence in ('low','medium','high')),
 is_confirmed_quote boolean not null default false,
 valid_until timestamptz,
 notes text,
 created_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index if not exists idx_opportunity_cost_estimates_opportunity on public.opportunity_cost_estimates(opportunity_id,created_at desc);
alter table public.opportunity_cost_estimates enable row level security;
drop policy if exists "team read opportunity cost estimates" on public.opportunity_cost_estimates;
create policy "team read opportunity cost estimates" on public.opportunity_cost_estimates for select to authenticated using (private.is_team_member());
drop policy if exists "team insert opportunity cost estimates" on public.opportunity_cost_estimates;
create policy "team insert opportunity cost estimates" on public.opportunity_cost_estimates for insert to authenticated with check (private.has_write_access() and (created_by is null or created_by=(select auth.uid())));
drop policy if exists "team update opportunity cost estimates" on public.opportunity_cost_estimates;
create policy "team update opportunity cost estimates" on public.opportunity_cost_estimates for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
drop policy if exists "owner delete opportunity cost estimates" on public.opportunity_cost_estimates;
create policy "owner delete opportunity cost estimates" on public.opportunity_cost_estimates for delete to authenticated using (private.is_owner_or_admin());
drop trigger if exists opportunity_cost_estimates_updated_at on public.opportunity_cost_estimates;
create trigger opportunity_cost_estimates_updated_at before update on public.opportunity_cost_estimates for each row execute function public.set_updated_at();
