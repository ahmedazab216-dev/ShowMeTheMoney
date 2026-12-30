-- Global partner platform applications and complete message history.
-- Geographic scope is intentionally worldwide; country is descriptive, never a filter.
create table if not exists public.global_partnerships (
  id uuid primary key default gen_random_uuid(),
  platform_name text not null,
  country text,
  platform_type text not null default 'marketplace',
  website text,
  contact_name text,
  contact_email text,
  preferred_channel text not null default 'email',
  application_status text not null default 'not_started'
    check (application_status in ('not_started','drafting','sent','awaiting_reply','replied','under_review','approved','rejected','paused')),
  application_date timestamptz,
  last_contact_at timestamptz,
  next_follow_up_at timestamptz,
  external_thread_id text,
  notes text,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists global_partnerships_platform_country_uidx
  on public.global_partnerships (lower(platform_name), lower(coalesce(country,'')));
create index if not exists global_partnerships_follow_up_idx
  on public.global_partnerships (next_follow_up_at) where next_follow_up_at is not null;
create table if not exists public.global_partnership_messages (
  id uuid primary key default gen_random_uuid(),
  partnership_id uuid not null references public.global_partnerships(id) on delete cascade,
  direction text not null check (direction in ('outbound','inbound')),
  channel text not null default 'email',
  subject text,
  message_body text not null,
  message_at timestamptz not null default now(),
  external_message_id text,
  attachment_urls text[] not null default '{}',
  response_status text,
  created_by uuid references public.profiles(id),
  created_at timestamptz not null default now()
);
create unique index if not exists global_partnership_messages_external_id_uidx
  on public.global_partnership_messages (external_message_id) where external_message_id is not null;
create index if not exists global_partnership_messages_thread_idx
  on public.global_partnership_messages (partnership_id, message_at desc);
alter table public.global_partnerships enable row level security;
alter table public.global_partnership_messages enable row level security;
drop policy if exists global_partnerships_team_read on public.global_partnerships;
create policy global_partnerships_team_read on public.global_partnerships for select to authenticated using (private.is_team_member());
drop policy if exists global_partnerships_team_insert on public.global_partnerships;
create policy global_partnerships_team_insert on public.global_partnerships for insert to authenticated with check (private.has_write_access());
drop policy if exists global_partnerships_team_update on public.global_partnerships;
create policy global_partnerships_team_update on public.global_partnerships for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
drop policy if exists global_partnerships_owner_delete on public.global_partnerships;
create policy global_partnerships_owner_delete on public.global_partnerships for delete to authenticated using (private.is_owner_or_admin());
drop policy if exists global_partnership_messages_team_read on public.global_partnership_messages;
create policy global_partnership_messages_team_read on public.global_partnership_messages for select to authenticated using (private.is_team_member());
drop policy if exists global_partnership_messages_team_insert on public.global_partnership_messages;
create policy global_partnership_messages_team_insert on public.global_partnership_messages for insert to authenticated with check (private.has_write_access());
drop policy if exists global_partnership_messages_team_update on public.global_partnership_messages;
create policy global_partnership_messages_team_update on public.global_partnership_messages for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
drop policy if exists global_partnership_messages_owner_delete on public.global_partnership_messages;
create policy global_partnership_messages_owner_delete on public.global_partnership_messages for delete to authenticated using (private.is_owner_or_admin());
