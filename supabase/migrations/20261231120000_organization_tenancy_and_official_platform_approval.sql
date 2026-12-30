-- Aytoman Global: multi-organization tenancy, isolation and platform-approval controls.
-- Existing records are preserved and assigned to the initial Aytoman Global organization.
-- This migration must be validated in disposable CI before any production deployment.

create table if not exists public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  status text not null default 'active' check (status in ('active','suspended','closed')),
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists active_organization_id uuid references public.organizations(id);

create table if not exists public.organization_memberships (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null check (role in ('owner','admin','staff','viewer')),
  status text not null default 'active' check (status in ('invited','active','suspended','removed')),
  is_default boolean not null default false,
  invited_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, user_id)
);

create unique index if not exists organization_memberships_one_default_per_user
  on public.organization_memberships(user_id) where is_default and status='active';
create index if not exists organization_memberships_user_status_idx
  on public.organization_memberships(user_id,status);
create index if not exists organization_memberships_org_role_idx
  on public.organization_memberships(organization_id,role,status);

create or replace function private.bootstrap_organization_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.created_by is not null then
    insert into public.organization_memberships
      (organization_id,user_id,role,status,is_default,invited_by)
    values (
      new.id,new.created_by,'owner','active',
      not exists (
        select 1 from public.organization_memberships m
        where m.user_id=new.created_by and m.status='active' and m.is_default
      ),
      new.created_by
    )
    on conflict (organization_id,user_id) do update
      set role='owner',status='active',is_default=excluded.is_default,updated_at=now();
    update public.profiles
       set active_organization_id=new.id,updated_at=now()
     where id=new.created_by;
  end if;
  return new;
end;
$$;

drop trigger if exists organizations_bootstrap_owner on public.organizations;
create trigger organizations_bootstrap_owner
after insert on public.organizations
for each row execute function private.bootstrap_organization_owner();

insert into public.organizations (name,slug,created_by)
select 'Aytoman Global','aytoman-global',
       (select p.id from public.profiles p where p.role='owner' and p.is_active order by p.created_at limit 1)
on conflict (slug) do nothing;

-- Existing active team profiles become members of the initial organization.
insert into public.organization_memberships
  (organization_id,user_id,role,status,is_default)
select o.id,p.id,case when p.role in ('owner','admin','staff','viewer') then p.role else 'viewer' end,'active',true
from public.organizations o
cross join public.profiles p
where o.slug='aytoman-global' and p.is_active
on conflict (organization_id,user_id) do update
set role=excluded.role,status='active',is_default=true,updated_at=now();

update public.profiles
set active_organization_id=(select id from public.organizations where slug='aytoman-global')
where active_organization_id is null and is_active;

create index if not exists profiles_active_organization_id_idx
  on public.profiles(active_organization_id);

create or replace function private.set_new_member_active_organization()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status='active' then
    update public.profiles
       set active_organization_id=new.organization_id,updated_at=now()
     where id=new.user_id
       and (active_organization_id is null or new.is_default);
  end if;
  return new;
end;
$$;

drop trigger if exists organization_membership_set_active_org on public.organization_memberships;
create trigger organization_membership_set_active_org
after insert or update of status,is_default,organization_id
on public.organization_memberships
for each row execute function private.set_new_member_active_organization();

create or replace function private.current_organization_id()
returns uuid
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (
      select p.active_organization_id
      from public.profiles p
      join public.organization_memberships m
        on m.organization_id=p.active_organization_id and m.user_id=p.id and m.status='active'
      join public.organizations o on o.id=m.organization_id and o.status='active'
      where p.id=(select auth.uid()) and p.is_active
      limit 1
    ),
    (select o.id from public.organizations o where o.slug='aytoman-global' and o.status='active' limit 1)
  );
$$;

create or replace function private.is_org_member(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.organization_memberships m
    join public.organizations o on o.id=m.organization_id
    where m.organization_id=p_organization_id
      and m.user_id=(select auth.uid())
      and m.status='active'
      and o.status='active'
      and exists (select 1 from public.profiles p where p.id=m.user_id and p.is_active and p.active_organization_id=p_organization_id)
  );
$$;

create or replace function private.can_view_organization(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.organization_memberships m
    join public.organizations o on o.id=m.organization_id
    where m.organization_id=p_organization_id
      and m.user_id=(select auth.uid())
      and m.status='active'
      and o.status='active'
  );
$$;

create or replace function private.has_org_write_access(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.organization_memberships m
    join public.organizations o on o.id=m.organization_id
    where m.organization_id=p_organization_id
      and m.user_id=(select auth.uid())
      and m.status='active'
      and m.role in ('owner','admin','staff')
      and o.status='active'
      and exists (select 1 from public.profiles p where p.id=m.user_id and p.is_active and p.active_organization_id=p_organization_id)
  );
$$;

create or replace function private.is_org_owner_or_admin(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.organization_memberships m
    join public.organizations o on o.id=m.organization_id
    where m.organization_id=p_organization_id
      and m.user_id=(select auth.uid())
      and m.status='active'
      and m.role in ('owner','admin')
      and o.status='active'
      and exists (select 1 from public.profiles p where p.id=m.user_id and p.is_active and p.active_organization_id=p_organization_id)
  );
$$;

create or replace function private.is_platform_owner()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.profiles p
    where p.id=(select auth.uid()) and p.is_active and p.role='owner'
  );
$$;

create or replace function private.prevent_organization_transfer()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.organization_id is distinct from new.organization_id then
    raise exception 'Moving a record between organizations is not permitted; use an audited transfer workflow';
  end if;
  return new;
end;
$$;

create or replace function private.enforce_same_organization_references()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  i integer;
  v_fk uuid;
  v_parent_org uuid;
  v_rows integer;
begin
  if new.organization_id is null then
    raise exception 'organization_id is required';
  end if;

  i := 0;
  while i < tg_nargs loop
    v_fk := nullif(to_jsonb(new)->>tg_argv[i], '')::uuid;
    if v_fk is not null then
      execute format('select organization_id from public.%I where id=$1', tg_argv[i+1])
        into v_parent_org using v_fk;
      get diagnostics v_rows = row_count;
      if v_rows = 0 then
        raise exception 'Referenced % record is unavailable in this organization', tg_argv[i+1]
          using errcode='23503';
      end if;
      if v_parent_org is distinct from new.organization_id then
        raise exception 'Cross-organization reference rejected for %', tg_argv[i]
          using errcode='23514';
      end if;
    end if;
    i := i + 2;
  end loop;
  return new;
end;
$$;

grant usage on schema private to authenticated;
grant execute on function private.current_organization_id() to authenticated;
grant execute on function private.is_org_member(uuid) to authenticated;
grant execute on function private.can_view_organization(uuid) to authenticated;
grant execute on function private.has_org_write_access(uuid) to authenticated;
grant execute on function private.is_org_owner_or_admin(uuid) to authenticated;
grant execute on function private.is_platform_owner() to authenticated;

-- Complete the fresh-install baseline for CRM modules that existed in the live database
-- but were not represented in the disposable CI bootstrap schema.
create table if not exists public.supplier_quotes (
  id uuid primary key default gen_random_uuid(),
  rfq_id uuid not null references public.rfqs(id) on delete cascade,
  supplier_id uuid not null references public.suppliers(id) on delete restrict,
  quote_reference text,
  currency text not null default 'USD',
  incoterm text,
  total_amount numeric,
  freight_amount numeric,
  validity_date date,
  production_lead_days integer,
  payment_terms text,
  sample_terms text,
  quote_status text not null default 'received',
  verification_notes text,
  source_document_url text,
  notes text,
  received_at timestamptz not null default now(),
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.quote_items (
  id uuid primary key default gen_random_uuid(),
  quote_id uuid not null references public.supplier_quotes(id) on delete cascade,
  rfq_item_id uuid references public.rfq_items(id) on delete set null,
  product_name text not null,
  quantity numeric,
  unit_price numeric,
  line_total numeric,
  specifications text,
  created_at timestamptz not null default now()
);

create table if not exists public.interactions (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid references public.buyers(id) on delete set null,
  supplier_id uuid references public.suppliers(id) on delete set null,
  rfq_id uuid references public.rfqs(id) on delete set null,
  deal_id uuid references public.deals(id) on delete set null,
  channel text not null default 'email',
  direction text not null default 'outbound',
  subject text,
  summary text not null,
  outcome text,
  follow_up_at timestamptz,
  external_message_id text,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  due_at timestamptz,
  status text not null default 'open',
  priority text not null default 'normal',
  buyer_id uuid references public.buyers(id) on delete set null,
  supplier_id uuid references public.suppliers(id) on delete set null,
  rfq_id uuid references public.rfqs(id) on delete set null,
  deal_id uuid references public.deals(id) on delete set null,
  assigned_to uuid references public.profiles(id),
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.deals add column if not exists quote_id uuid references public.supplier_quotes(id) on delete set null;

create unique index if not exists supplier_quotes_rfq_id_supplier_id_quote_reference_key
  on public.supplier_quotes(rfq_id,supplier_id,quote_reference);

-- Numbered RFQs and deals need database-generated identifiers on fresh installations too.
alter table public.rfqs add column if not exists rfq_number bigint;
create sequence if not exists public.rfq_number_seq;
create sequence if not exists public.deal_number_seq;
update public.rfqs set rfq_number=nextval('public.rfq_number_seq') where rfq_number is null;
update public.deals set deal_number=nextval('public.deal_number_seq') where deal_number is null;
select setval('public.rfq_number_seq',greatest(coalesce((select max(rfq_number)+1 from public.rfqs),1),1),false);
select setval('public.deal_number_seq',greatest(coalesce((select max(deal_number)+1 from public.deals),1),1),false);
alter table public.rfqs alter column rfq_number set default nextval('public.rfq_number_seq');
alter table public.rfqs alter column rfq_number set not null;
alter table public.deals alter column deal_number set default nextval('public.deal_number_seq');
create unique index if not exists rfqs_rfq_number_key on public.rfqs(rfq_number);
create unique index if not exists deals_deal_number_key on public.deals(deal_number);
grant usage,select on sequence public.rfq_number_seq to authenticated;
grant usage,select on sequence public.deal_number_seq to authenticated;

create index if not exists supplier_quotes_rfq_idx on public.supplier_quotes(rfq_id);
create index if not exists supplier_quotes_supplier_idx on public.supplier_quotes(supplier_id);
create index if not exists quote_items_quote_idx on public.quote_items(quote_id);
create index if not exists interactions_follow_up_idx on public.interactions(follow_up_at);
create index if not exists tasks_due_status_idx on public.tasks(status,due_at);

-- Tenant-owned business records. The existing rows are retained in the initial organization.
do $$
declare
  v_table text;
  v_org_id uuid;
  v_policy record;
  v_tables text[] := array[
    'aqiqah_institution_messages','aqiqah_institution_prospects','buyers',
    'commission_terms','commissions','deals','discovery_demand_signals',
    'discovery_sources','global_partnership_messages','global_partnerships',
    'interactions','opportunity_cost_estimates','opportunity_matches',
    'opportunity_verification_events','quote_items','rfq_items','rfqs',
    'sourcing_opportunities','supplier_quotes','suppliers','tasks'
  ];
begin
  select id into v_org_id from public.organizations where slug='aytoman-global';
  if v_org_id is null then raise exception 'Initial Aytoman Global organization was not created'; end if;

  foreach v_table in array v_tables loop
    execute format('alter table public.%I add column if not exists organization_id uuid references public.organizations(id)',v_table);
    execute format('update public.%I set organization_id=$1 where organization_id is null',v_table) using v_org_id;
    execute format('alter table public.%I alter column organization_id set default private.current_organization_id()',v_table);
    execute format('alter table public.%I alter column organization_id set not null',v_table);
    execute format('create index if not exists %I on public.%I(organization_id)',v_table||'_organization_id_idx',v_table);
    execute format('alter table public.%I enable row level security',v_table);
    execute format('drop trigger if exists %I on public.%I',v_table||'_prevent_org_transfer',v_table);
    execute format('create trigger %I before update of organization_id on public.%I for each row execute function private.prevent_organization_transfer()',v_table||'_prevent_org_transfer',v_table);

    for v_policy in
      select policyname from pg_policies
      where schemaname='public' and tablename=v_table
    loop
      execute format('drop policy %I on public.%I',v_policy.policyname,v_table);
    end loop;

    execute format('create policy %I on public.%I for select to authenticated using (private.is_org_member(organization_id))',v_table||'_org_select',v_table);
    execute format('create policy %I on public.%I for insert to authenticated with check (private.has_org_write_access(organization_id))',v_table||'_org_insert',v_table);
    execute format('create policy %I on public.%I for update to authenticated using (private.has_org_write_access(organization_id)) with check (private.has_org_write_access(organization_id))',v_table||'_org_update',v_table);
    execute format('create policy %I on public.%I for delete to authenticated using (private.is_org_owner_or_admin(organization_id))',v_table||'_org_delete',v_table);
  end loop;
end;
$$;

create or replace function public.set_active_organization(p_organization_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.can_view_organization(p_organization_id) then
    raise exception 'You are not an active member of this organization';
  end if;
  update public.profiles
     set active_organization_id=p_organization_id,updated_at=now()
   where id=(select auth.uid()) and is_active;
  if not found then raise exception 'Active profile not found'; end if;
end;
$$;
grant execute on function public.set_active_organization(uuid) to authenticated;

alter table public.organizations enable row level security;
alter table public.organization_memberships enable row level security;
drop policy if exists organizations_member_read on public.organizations;
create policy organizations_member_read on public.organizations
  for select to authenticated using (private.can_view_organization(id));
drop policy if exists organizations_owner_insert on public.organizations;
create policy organizations_owner_insert on public.organizations
  for insert to authenticated with check (private.is_platform_owner() and created_by=(select auth.uid()));
drop policy if exists organizations_admin_update on public.organizations;
create policy organizations_admin_update on public.organizations
  for update to authenticated using (private.is_org_owner_or_admin(id))
  with check (private.is_org_owner_or_admin(id));
drop policy if exists organization_memberships_member_read on public.organization_memberships;
create policy organization_memberships_member_read on public.organization_memberships
  for select to authenticated using (private.can_view_organization(organization_id) or user_id=(select auth.uid()));
drop policy if exists organization_memberships_admin_insert on public.organization_memberships;
create policy organization_memberships_admin_insert on public.organization_memberships
  for insert to authenticated with check (private.is_org_owner_or_admin(organization_id));
drop policy if exists organization_memberships_admin_update on public.organization_memberships;
create policy organization_memberships_admin_update on public.organization_memberships
  for update to authenticated using (private.is_org_owner_or_admin(organization_id))
  with check (private.is_org_owner_or_admin(organization_id));
drop policy if exists organization_memberships_admin_delete on public.organization_memberships;
create policy organization_memberships_admin_delete on public.organization_memberships
  for delete to authenticated using (private.is_org_owner_or_admin(organization_id));

-- Global profile role management is reserved for the platform owner; tenant roles live in memberships.
drop policy if exists "owners delete profiles" on public.profiles;
create policy profiles_platform_owner_delete on public.profiles
  for delete to authenticated using (private.is_platform_owner());
drop policy if exists "owners insert profiles" on public.profiles;
create policy profiles_platform_owner_insert on public.profiles
  for insert to authenticated with check (private.is_platform_owner());
drop policy if exists "owners update profiles" on public.profiles;
create policy profiles_platform_owner_update on public.profiles
  for update to authenticated using (private.is_platform_owner())
  with check (private.is_platform_owner());

-- Profile details are visible only to the signed-in user and members of the same active organization.
drop policy if exists "team read profiles" on public.profiles;
drop policy if exists profiles_org_read on public.profiles;
create policy profiles_org_read on public.profiles
  for select to authenticated
  using (
    id=(select auth.uid())
    or exists (
      select 1 from public.organization_memberships m
      where m.user_id=profiles.id
        and m.organization_id=private.current_organization_id()
        and m.status='active'
    )
  );

-- Enforce same-organization foreign-key relationships in addition to RLS.
do $$
declare
  v_item text[];
  v_table text;
  v_trigger text;
begin
  for v_item in
    select array[x.table_name,x.column_name,x.parent_table]
    from (values
      ('rfqs','buyer_id','buyers'),
      ('rfq_items','rfq_id','rfqs'),
      ('supplier_quotes','rfq_id','rfqs'),
      ('supplier_quotes','supplier_id','suppliers'),
      ('quote_items','quote_id','supplier_quotes'),
      ('quote_items','rfq_item_id','rfq_items'),
      ('deals','buyer_id','buyers'),
      ('deals','supplier_id','suppliers'),
      ('deals','rfq_id','rfqs'),
      ('deals','quote_id','supplier_quotes'),
      ('deals','opportunity_id','sourcing_opportunities'),
      ('commission_terms','deal_id','deals'),
      ('commissions','deal_id','deals'),
      ('commissions','commission_terms_id','commission_terms'),
      ('interactions','buyer_id','buyers'),
      ('interactions','supplier_id','suppliers'),
      ('interactions','rfq_id','rfqs'),
      ('interactions','deal_id','deals'),
      ('tasks','buyer_id','buyers'),
      ('tasks','supplier_id','suppliers'),
      ('tasks','rfq_id','rfqs'),
      ('tasks','deal_id','deals'),
      ('sourcing_opportunities','supplier_id','suppliers'),
      ('sourcing_opportunities','discovery_source_id','discovery_sources'),
      ('discovery_demand_signals','discovery_source_id','discovery_sources'),
      ('opportunity_matches','opportunity_id','sourcing_opportunities'),
      ('opportunity_matches','rfq_id','rfqs'),
      ('opportunity_matches','rfq_item_id','rfq_items'),
      ('opportunity_matches','deal_id','deals'),
      ('opportunity_cost_estimates','opportunity_id','sourcing_opportunities'),
      ('opportunity_verification_events','opportunity_id','sourcing_opportunities'),
      ('opportunity_verification_events','supplier_id','suppliers'),
      ('global_partnership_messages','partnership_id','global_partnerships'),
      ('aqiqah_institution_messages','prospect_id','aqiqah_institution_prospects')
    ) as x(table_name,column_name,parent_table)
  loop
    v_table := v_item[1];
    v_trigger := left(v_table||'_'||v_item[2]||'_same_org',60);
    execute format('drop trigger if exists %I on public.%I',v_trigger,v_table);
    execute format(
      'create trigger %I before insert or update on public.%I for each row execute function private.enforce_same_organization_references(%L,%L)',
      v_trigger,v_table,v_item[2],v_item[3]
    );
  end loop;
end;
$$;

-- Geographic fields must be supplied explicitly; no Tanzania or China auto-selection.
-- The CI baseline may be older than the live CRM schema, so add these fields if absent.
alter table public.buyers add column if not exists country text;
alter table public.suppliers add column if not exists country text;
alter table public.buyers alter column country drop default;
alter table public.suppliers alter column country drop default;
alter table public.rfqs alter column destination_country drop default;

-- Deduplication keys are scoped to each organization rather than shared globally.
drop index if exists public.global_partnerships_platform_country_uidx;
create unique index global_partnerships_platform_country_uidx
  on public.global_partnerships(organization_id,lower(platform_name),lower(coalesce(country,'')));
drop index if exists public.aqiqah_institution_prospects_name_country_uidx;
create unique index aqiqah_institution_prospects_name_country_uidx
  on public.aqiqah_institution_prospects(organization_id,lower(institution_name),lower(coalesce(country,'')));
alter table public.discovery_sources drop constraint if exists discovery_sources_source_url_key;
create unique index discovery_sources_source_url_org_uidx
  on public.discovery_sources(organization_id,source_url);
drop index if exists public.global_partnership_messages_external_id_uidx;
create unique index global_partnership_messages_external_id_uidx
  on public.global_partnership_messages(organization_id,external_message_id)
  where external_message_id is not null;
drop index if exists public.aqiqah_messages_external_id_uidx;
create unique index aqiqah_messages_external_id_uidx
  on public.aqiqah_institution_messages(organization_id,external_message_id)
  where external_message_id is not null;

-- Official API/platform integration is a separate, evidence-backed state from an application approval.
alter table public.global_partnerships
  add column if not exists integration_status text not null default 'not_requested',
  add column if not exists integration_approval_reference text,
  add column if not exists integration_approved_at timestamptz,
  add column if not exists integration_verified_by uuid references public.profiles(id),
  add column if not exists integration_method text;

alter table public.global_partnerships
  drop constraint if exists global_partnerships_integration_status_check;
alter table public.global_partnerships
  add constraint global_partnerships_integration_status_check
  check (integration_status in ('not_requested','approval_requested','approved','credentials_pending','connected','rejected','suspended'));
alter table public.global_partnerships
  drop constraint if exists global_partnerships_integration_evidence_check;
alter table public.global_partnerships
  add constraint global_partnerships_integration_evidence_check
  check (
    integration_status not in ('approved','credentials_pending','connected')
    or (nullif(trim(integration_approval_reference),'') is not null and integration_approved_at is not null)
  );

create index if not exists global_partnerships_integration_status_idx
  on public.global_partnerships(organization_id,integration_status);

create or replace function private.guard_official_platform_integration()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.integration_status in ('approved','credentials_pending','connected')
     and (nullif(trim(new.integration_approval_reference),'') is null or new.integration_approved_at is null) then
    raise exception 'Official platform integration requires documented approval evidence and approval date';
  end if;
  if new.integration_status='connected' and nullif(trim(new.integration_method),'') is null then
    raise exception 'Connected platform status requires a documented integration method';
  end if;
  return new;
end;
$$;

drop trigger if exists global_partnerships_official_integration_guard on public.global_partnerships;
create trigger global_partnerships_official_integration_guard
before insert or update of integration_status,integration_approval_reference,integration_approved_at,integration_method
on public.global_partnerships
for each row execute function private.guard_official_platform_integration();
