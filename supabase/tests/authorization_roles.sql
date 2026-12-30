-- Runs only against the disposable local Supabase database created by GitHub Actions.
\set ON_ERROR_STOP on
begin;

insert into auth.users
  (id, aud, role, email, encrypted_password, email_confirmed_at,
   raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('10000000-0000-4000-8000-000000000001','authenticated','authenticated','owner-ci@example.invalid','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000002','authenticated','authenticated','staff-ci@example.invalid','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000003','authenticated','authenticated','viewer-ci@example.invalid','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000004','authenticated','authenticated','inactive-ci@example.invalid','',now(),'{}','{}',now(),now()),
  ('10000000-0000-4000-8000-000000000005','authenticated','authenticated','tenant-two-owner-ci@example.invalid','',now(),'{}','{}',now(),now())
on conflict (id) do nothing;

insert into public.profiles (id, email, role, is_active)
values
  ('10000000-0000-4000-8000-000000000001','owner-ci@example.invalid','owner',true),
  ('10000000-0000-4000-8000-000000000002','staff-ci@example.invalid','staff',true),
  ('10000000-0000-4000-8000-000000000003','viewer-ci@example.invalid','viewer',true),
  ('10000000-0000-4000-8000-000000000004','inactive-ci@example.invalid','staff',false),
  ('10000000-0000-4000-8000-000000000005','tenant-two-owner-ci@example.invalid','owner',true)
on conflict (id) do update
set role=excluded.role, is_active=excluded.is_active;

insert into public.organizations (id,name,slug,created_by)
values ('30000000-0000-4000-8000-000000000002','Second CI Tenant','second-ci-tenant','10000000-0000-4000-8000-000000000005')
on conflict (slug) do nothing;

insert into public.organization_memberships (organization_id,user_id,role,status,is_default)
select o.id,u.user_id,u.role,'active',true
from public.organizations o
cross join (values
 ('10000000-0000-4000-8000-000000000001'::uuid,'owner'::text),
 ('10000000-0000-4000-8000-000000000002'::uuid,'staff'::text),
 ('10000000-0000-4000-8000-000000000003'::uuid,'viewer'::text),
 ('10000000-0000-4000-8000-000000000004'::uuid,'staff'::text)
) as u(user_id,role)
where o.slug='aytoman-global'
on conflict (organization_id,user_id) do update
set role=excluded.role,status='active',is_default=true;

insert into public.organization_memberships (organization_id,user_id,role,status,is_default)
select o.id,'10000000-0000-4000-8000-000000000005','owner','active',true
from public.organizations o where o.slug='second-ci-tenant'
on conflict (organization_id,user_id) do update
set role=excluded.role,status='active',is_default=true;

-- The same user may belong to multiple organizations but has only one active workspace at a time.
insert into public.organization_memberships (organization_id,user_id,role,status,is_default)
select o.id,'10000000-0000-4000-8000-000000000001','viewer','active',false
from public.organizations o where o.slug='second-ci-tenant'
on conflict (organization_id,user_id) do update
set role='viewer',status='active',is_default=false;

update public.profiles p
set active_organization_id=o.id
from public.organizations o
where o.slug='aytoman-global'
  and p.id in (
    '10000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000003',
    '10000000-0000-4000-8000-000000000004'
  );
update public.profiles p
set active_organization_id=o.id
from public.organizations o
where o.slug='second-ci-tenant'
  and p.id='10000000-0000-4000-8000-000000000005';

insert into public.sourcing_opportunities (id, title, created_by, organization_id)
values
 ('20000000-0000-4000-8000-000000000001','CI role-matrix seed','10000000-0000-4000-8000-000000000001',
  (select id from public.organizations where slug='aytoman-global')),
 ('20000000-0000-4000-8000-000000000002','CI second-tenant seed','10000000-0000-4000-8000-000000000005',
  (select id from public.organizations where slug='second-ci-tenant'));

insert into public.global_partnerships (id,platform_name,organization_id)
values ('40000000-0000-4000-8000-000000000002','Second tenant platform',
        (select id from public.organizations where slug='second-ci-tenant'));

-- Owner: team read, write, and delete.
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
do $$
declare v_rows integer; v_partnership_id uuid;
begin
  if (select count(*) from public.sourcing_opportunities) <> 1 then
    raise exception 'TEST FAILURE: owner can see records outside their organization or cannot read own data';
  end if;
  if exists (select 1 from public.sourcing_opportunities where title='CI second-tenant seed') then
    raise exception 'TEST FAILURE: owner can read another organization opportunity';
  end if;
  begin
    insert into public.global_partnership_messages (partnership_id,organization_id,direction,message_body)
    values ('40000000-0000-4000-8000-000000000002',
            (select id from public.organizations where slug='aytoman-global'),
            'outbound','Cross-tenant message must fail');
    raise exception 'TEST FAILURE: cross-organization message reference unexpectedly succeeded';
  exception when check_violation then
    null;
  end;
  insert into public.sourcing_opportunities (title,organization_id)
  values ('CI owner insert',(select active_organization_id from public.profiles where id='10000000-0000-4000-8000-000000000001'));

  -- An application record cannot claim an official API connection without written approval evidence.
  insert into public.global_partnerships (platform_name,organization_id)
  values ('CI official integration guard',(select active_organization_id from public.profiles where id='10000000-0000-4000-8000-000000000001')) returning id into v_partnership_id;
  begin
    update public.global_partnerships
       set integration_status='connected',integration_method='official_api'
     where platform_name='CI official integration guard';
    raise exception 'TEST FAILURE: official connection accepted without approval evidence';
  exception when raise_exception then
    if sqlerrm like 'TEST FAILURE:%' then raise; end if;
    if sqlerrm not like '%requires documented approval evidence%' then raise; end if;
  end;
  update public.global_partnerships
     set integration_status='connected',
         integration_approval_reference='https://evidence.example.invalid/official-approval',
         integration_approved_at=now(),
         integration_method='official_api'
   where platform_name='CI official integration guard';

  delete from public.sourcing_opportunities where id='20000000-0000-4000-8000-000000000001';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'TEST FAILURE: owner could not delete opportunity'; end if;
end $$;

-- Switching to a second organization changes the RLS scope and applies that organization's role.
select public.set_active_organization((select id from public.organizations where slug='second-ci-tenant'));
do $$
declare v_count integer;
begin
  select count(*) into v_count from public.sourcing_opportunities;
  if v_count <> 1 or not exists (select 1 from public.sourcing_opportunities where title='CI second-tenant seed') then
    raise exception 'TEST FAILURE: active organization switch did not scope records to the selected organization';
  end if;
  begin
    insert into public.sourcing_opportunities (title,organization_id)
    values ('CI cross-org viewer insert',(select id from public.organizations where slug='second-ci-tenant'));
    raise exception 'TEST FAILURE: viewer membership in selected organization could write';
  exception when insufficient_privilege then
    null;
  end;
end $$;
select public.set_active_organization((select id from public.organizations where slug='aytoman-global'));

-- Staff: read/write, but cannot delete.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
do $$
declare v_rows integer;
begin
  insert into public.sourcing_opportunities (title,organization_id)
  values ('CI staff insert',(select active_organization_id from public.profiles where id='10000000-0000-4000-8000-000000000002'));
  update public.sourcing_opportunities set title='CI staff update' where title='CI staff insert';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'TEST FAILURE: staff could not update an opportunity'; end if;
  delete from public.sourcing_opportunities where title='CI staff update';
  get diagnostics v_rows = row_count;
  if v_rows <> 0 then raise exception 'TEST FAILURE: staff unexpectedly deleted an opportunity'; end if;
end $$;

-- Viewer: read-only; writes must be rejected by RLS.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000003',true);
do $$
begin
  if (select count(*) from public.sourcing_opportunities) < 1 then
    raise exception 'TEST FAILURE: active viewer cannot read team opportunity';
  end if;
  begin
    insert into public.sourcing_opportunities (title,organization_id)
    values ('CI forbidden viewer insert',(select active_organization_id from public.profiles where id='10000000-0000-4000-8000-000000000003'));
    raise exception 'TEST FAILURE: viewer insert unexpectedly succeeded';
  exception when insufficient_privilege then
    null;
  end;
end $$;

-- A second organization's owner sees only that organization's data.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000005',true);
do $$
declare v_count integer;
begin
  select count(*) into v_count from public.sourcing_opportunities;
  if v_count <> 1 then
    raise exception 'TEST FAILURE: second organization owner can see records outside their organization or cannot read own data';
  end if;
  if not exists (select 1 from public.sourcing_opportunities where title='CI second-tenant seed') then
    raise exception 'TEST FAILURE: second organization owner cannot see its own seed record';
  end if;
  if exists (select 1 from public.sourcing_opportunities where title='CI role-matrix seed') then
    raise exception 'TEST FAILURE: second organization owner can read Aytoman Global data';
  end if;
end $$;

-- Inactive profile: no team read and no writes.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
do $$
begin
  if (select count(*) from public.sourcing_opportunities) <> 0 then
    raise exception 'TEST FAILURE: inactive profile can read team opportunities';
  end if;
  begin
    insert into public.sourcing_opportunities (title,organization_id)
    values ('CI forbidden inactive insert',(select active_organization_id from public.profiles where id='10000000-0000-4000-8000-000000000004'));
    raise exception 'TEST FAILURE: inactive profile insert unexpectedly succeeded';
  exception when insufficient_privilege then
    null;
  end;
end $$;

rollback;
