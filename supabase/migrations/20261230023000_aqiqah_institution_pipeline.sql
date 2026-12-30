create table if not exists public.aqiqah_institution_prospects (
 id uuid primary key default gen_random_uuid(),
 institution_name text not null,
 country text,
 official_website text,
 official_email text,
 published_phone text,
 department text,
 programme_evidence_url text,
 programme_evidence_date date,
 qualification_class text not null default 'C' check (qualification_class in ('A','B','C','D')),
 contact_status text not null default 'not_contacted' check (contact_status in ('not_contacted','sent','awaiting_reply','replied','follow_up_due','not_interested','unverified')),
 partnership_terms text,
 legal_requirements jsonb not null default '{}'::jsonb,
 livestock_requirements jsonb not null default '{}'::jsonb,
 service_categories text[] not null default '{}',
 known_local_partner text,
 source_urls text[] not null default '{}',
 next_action text,
 last_verified_at timestamptz,
 notes text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create unique index if not exists aqiqah_institution_prospects_name_country_uidx
 on public.aqiqah_institution_prospects(lower(institution_name),lower(coalesce(country,'')));
create index if not exists aqiqah_institution_prospects_class_idx
 on public.aqiqah_institution_prospects(qualification_class,contact_status);
alter table public.aqiqah_institution_prospects enable row level security;
drop policy if exists aqiqah_prospects_team_read on public.aqiqah_institution_prospects;
create policy aqiqah_prospects_team_read on public.aqiqah_institution_prospects for select to authenticated using (private.is_team_member());
drop policy if exists aqiqah_prospects_team_insert on public.aqiqah_institution_prospects;
create policy aqiqah_prospects_team_insert on public.aqiqah_institution_prospects for insert to authenticated with check (private.has_write_access());
drop policy if exists aqiqah_prospects_team_update on public.aqiqah_institution_prospects;
create policy aqiqah_prospects_team_update on public.aqiqah_institution_prospects for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
drop policy if exists aqiqah_prospects_owner_delete on public.aqiqah_institution_prospects;
create policy aqiqah_prospects_owner_delete on public.aqiqah_institution_prospects for delete to authenticated using (private.is_owner_or_admin());
