alter table public.aqiqah_institution_prospects
 add column if not exists last_contact_at timestamptz,
 add column if not exists last_message_subject text,
 add column if not exists last_message_id text,
 add column if not exists last_message_thread_id text;
create table if not exists public.aqiqah_institution_messages (
 id uuid primary key default gen_random_uuid(),
 prospect_id uuid not null references public.aqiqah_institution_prospects(id) on delete cascade,
 direction text not null check (direction in ('outbound','inbound')),
 channel text not null default 'email',
 subject text,
 message_body text not null,
 message_at timestamptz not null,
 external_message_id text,
 external_thread_id text,
 response_status text,
 created_at timestamptz not null default now()
);
create unique index if not exists aqiqah_messages_external_id_uidx
 on public.aqiqah_institution_messages(external_message_id) where external_message_id is not null;
create index if not exists aqiqah_messages_thread_idx
 on public.aqiqah_institution_messages(prospect_id,message_at desc);
alter table public.aqiqah_institution_messages enable row level security;
drop policy if exists aqiqah_messages_team_read on public.aqiqah_institution_messages;
create policy aqiqah_messages_team_read on public.aqiqah_institution_messages for select to authenticated using (private.is_team_member());
drop policy if exists aqiqah_messages_team_insert on public.aqiqah_institution_messages;
create policy aqiqah_messages_team_insert on public.aqiqah_institution_messages for insert to authenticated with check (private.has_write_access());
drop policy if exists aqiqah_messages_team_update on public.aqiqah_institution_messages;
create policy aqiqah_messages_team_update on public.aqiqah_institution_messages for update to authenticated using (private.has_write_access()) with check (private.has_write_access());
drop policy if exists aqiqah_messages_owner_delete on public.aqiqah_institution_messages;
create policy aqiqah_messages_owner_delete on public.aqiqah_institution_messages for delete to authenticated using (private.is_owner_or_admin());
