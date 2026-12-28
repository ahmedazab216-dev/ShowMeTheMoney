-- Opportunity matching, evidence-based verification, and global source discovery.
alter table public.sourcing_opportunities
  add column if not exists ownership_evidence_url text,
  add column if not exists availability_evidence_url text,
  add column if not exists ownership_confirmed_at timestamptz,
  add column if not exists availability_confirmed_at timestamptz,
  add column if not exists verified_by uuid references auth.users(id),
  add column if not exists verified_at timestamptz,
  add column if not exists last_checked_at timestamptz,
  add column if not exists discovery_source_id uuid;

alter table public.suppliers
  add column if not exists registration_evidence_url text,
  add column if not exists identity_evidence_url text,
  add column if not exists verified_by uuid references auth.users(id),
  add column if not exists verified_at timestamptz,
  add column if not exists last_checked_at timestamptz,
  add column if not exists verification_notes text;

alter table public.deals add column if not exists opportunity_id uuid references public.sourcing_opportunities(id) on delete set null;
alter table public.opportunity_matches
  add column if not exists confidence_label text generated always as (case when match_score >= 85 then 'high' when match_score >= 65 then 'medium' else 'low' end) stored,
  add column if not exists deal_id uuid references public.deals(id) on delete set null;
create index if not exists idx_deals_opportunity_id on public.deals(opportunity_id);
create index if not exists idx_opportunity_matches_deal_id on public.opportunity_matches(deal_id);

create table if not exists public.opportunity_verification_events (
 id uuid primary key default gen_random_uuid(),
 opportunity_id uuid references public.sourcing_opportunities(id) on delete cascade,
 supplier_id uuid references public.suppliers(id) on delete cascade,
 event_type text not null check (event_type in ('supplier_contacted','identity_checked','ownership_evidence_received','availability_checked','stock_evidence_received','price_confirmed','rejected','verified','recheck')),
 outcome text not null default 'pending' check (outcome in ('pending','passed','failed','needs_more_evidence')),
 evidence_url text, notes text, performed_by uuid references auth.users(id), performed_at timestamptz not null default now(),
 constraint opportunity_verification_event_target check (opportunity_id is not null or supplier_id is not null)
);
create index if not exists idx_opportunity_verification_events_opportunity on public.opportunity_verification_events(opportunity_id,performed_at desc);
create index if not exists idx_opportunity_verification_events_supplier on public.opportunity_verification_events(supplier_id,performed_at desc);
alter table public.opportunity_verification_events enable row level security;
create policy "team read verification events" on public.opportunity_verification_events for select to authenticated using (private.is_team_member());
create policy "team write verification events" on public.opportunity_verification_events for insert to authenticated with check (private.has_write_access() and (performed_by is null or performed_by=auth.uid()));
create policy "owner delete verification events" on public.opportunity_verification_events for delete to authenticated using (private.is_owner_or_admin());
grant select,insert,update,delete on public.opportunity_verification_events to authenticated;

create table if not exists public.discovery_sources (
 id uuid primary key default gen_random_uuid(), source_name text not null, source_url text not null,
 source_type text not null default 'marketplace' check (source_type in ('marketplace','auction','liquidation','manufacturer','distributor','rss','other')),
 discovery_method text not null default 'manual' check (discovery_method in ('manual','rss','api','partner_feed')),
 countries text[] not null default '{}', categories text[] not null default '{}', enabled boolean not null default true,
 trust_level text not null default 'unrated' check (trust_level in ('unrated','low','medium','high')),
 last_checked_at timestamptz, last_result text, created_by uuid references auth.users(id),
 created_at timestamptz not null default now(), updated_at timestamptz not null default now(), unique(source_url)
);
alter table public.discovery_sources enable row level security;
create policy "team read discovery sources" on public.discovery_sources for select to authenticated using (private.is_team_member());
create policy "team write discovery sources" on public.discovery_sources for all to authenticated using (private.has_write_access()) with check (private.has_write_access());
grant select,insert,update,delete on public.discovery_sources to authenticated;
alter table public.sourcing_opportunities add constraint sourcing_opportunities_discovery_source_fk foreign key(discovery_source_id) references public.discovery_sources(id) on delete set null;

create or replace function public.refresh_opportunity_matches(p_opportunity_id uuid default null)
returns integer language plpgsql security invoker set search_path = ''
as $$
declare v_count integer := 0;
begin
 if auth.uid() is null or not private.is_team_member() then raise exception 'Team access required' using errcode='42501'; end if;
 with candidates as (
  select o.id opportunity_id,r.id rfq_id,ri.id rfq_item_id,
   least(100,
    (case when o.category is not null and lower(o.category)=lower(coalesce(ri.product_name,'')) then 30 else 0 end)+
    (case when o.brand is not null and lower(coalesce(ri.specifications,'')) like '%'||lower(o.brand)||'%' then 10 else 0 end)+
    (case when o.origin_country is not null and lower(coalesce(o.destination_notes,'')) like '%'||lower(r.destination_country)||'%' then 10 else 0 end)+
    (case when o.quantity is not null and ri.quantity is not null and o.quantity>=ri.quantity then 5 else 0 end)+
    (case when o.unit is not null and ri.unit is not null and lower(o.unit)=lower(ri.unit) then 5 else 0 end)+
    (case when o.currency=r.currency then 5 else 0 end)+
    (case when o.unit_price is not null and ri.target_unit_price is not null and o.currency=r.currency and o.unit_price<=ri.target_unit_price then 10 else 0 end)+
    least(40,(
      select count(*)*8 from
       (select distinct token from regexp_split_to_table(lower(concat_ws(' ',o.title,o.description,o.category,o.brand)),'[^a-z0-9]+') token where length(token)>2) ot
       join
       (select distinct token from regexp_split_to_table(lower(concat_ws(' ',ri.product_name,ri.specifications,r.title,r.description)),'[^a-z0-9]+') token where length(token)>2) rt using(token)
    ))
   )::numeric score,
   jsonb_build_array(
    case when o.category is not null and lower(o.category)=lower(coalesce(ri.product_name,'')) then jsonb_build_object('factor','category','weight',30,'result','exact') end,
    case when o.brand is not null and lower(coalesce(ri.specifications,'')) like '%'||lower(o.brand)||'%' then jsonb_build_object('factor','brand','weight',10,'result','mentioned') end,
    case when o.origin_country is not null and lower(coalesce(o.destination_notes,'')) like '%'||lower(r.destination_country)||'%' then jsonb_build_object('factor','destination_country','weight',10,'result','same_country') end,
    case when o.quantity is not null and ri.quantity is not null and o.quantity>=ri.quantity then jsonb_build_object('factor','quantity','weight',5,'result','sufficient') end,
    case when o.unit is not null and ri.unit is not null and lower(o.unit)=lower(ri.unit) then jsonb_build_object('factor','unit','weight',5,'result','same_unit') end,
    case when o.currency=r.currency then jsonb_build_object('factor','currency','weight',5,'result','same_currency') end,
    case when o.unit_price is not null and ri.target_unit_price is not null and o.currency=r.currency and o.unit_price<=ri.target_unit_price then jsonb_build_object('factor','price','weight',10,'result','within_target') end
   ) reasons
  from public.sourcing_opportunities o join public.rfqs r on r.status not in ('cancelled','lost','won')
  join public.rfq_items ri on ri.rfq_id=r.id
  where (p_opportunity_id is null or o.id=p_opportunity_id)
   and o.opportunity_status not in ('rejected','expired','closed_lost') and (o.expires_at is null or o.expires_at>now())
 ), scored as (
  select opportunity_id,rfq_id,rfq_item_id,score,
   (select coalesce(jsonb_agg(x),'[]'::jsonb) from jsonb_array_elements(reasons) x where x <> 'null'::jsonb)
   || jsonb_build_array(jsonb_build_object('factor','keyword_overlap','result','weighted','confidence',score)) match_reasons
  from candidates where score>=15
 ), upserted as (
  insert into public.opportunity_matches(opportunity_id,rfq_id,rfq_item_id,match_score,match_reasons,match_status)
  select opportunity_id,rfq_id,rfq_item_id,score,match_reasons,'suggested' from scored
  on conflict(opportunity_id,rfq_id,rfq_item_id) do update
   set match_score=excluded.match_score,match_reasons=excluded.match_reasons
   where public.opportunity_matches.match_status='suggested'
  returning 1
 ) select count(*) into v_count from upserted;
 return v_count;
end;
$$;
revoke all on function public.refresh_opportunity_matches(uuid) from public,anon;
grant execute on function public.refresh_opportunity_matches(uuid) to authenticated;
