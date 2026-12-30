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
  ('10000000-0000-4000-8000-000000000004','authenticated','authenticated','inactive-ci@example.invalid','',now(),'{}','{}',now(),now())
on conflict (id) do nothing;

insert into public.profiles (id, email, role, is_active)
values
  ('10000000-0000-4000-8000-000000000001','owner-ci@example.invalid','owner',true),
  ('10000000-0000-4000-8000-000000000002','staff-ci@example.invalid','staff',true),
  ('10000000-0000-4000-8000-000000000003','viewer-ci@example.invalid','viewer',true),
  ('10000000-0000-4000-8000-000000000004','inactive-ci@example.invalid','staff',false)
on conflict (id) do update
set role=excluded.role, is_active=excluded.is_active;

insert into public.sourcing_opportunities (id, title, created_by)
values ('20000000-0000-4000-8000-000000000001','CI role-matrix seed','10000000-0000-4000-8000-000000000001');

-- Owner: team read, write, and delete.
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000001',true);
do $$
declare v_rows integer;
begin
  if (select count(*) from public.sourcing_opportunities) <> 1 then
    raise exception 'TEST FAILURE: active owner cannot read team opportunity';
  end if;
  insert into public.sourcing_opportunities (title) values ('CI owner insert');
  delete from public.sourcing_opportunities where id='20000000-0000-4000-8000-000000000001';
  get diagnostics v_rows = row_count;
  if v_rows <> 1 then raise exception 'TEST FAILURE: owner could not delete opportunity'; end if;
end $$;

-- Staff: read/write, but cannot delete.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000002',true);
do $$
declare v_rows integer;
begin
  insert into public.sourcing_opportunities (title) values ('CI staff insert');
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
    insert into public.sourcing_opportunities (title) values ('CI forbidden viewer insert');
    raise exception 'TEST FAILURE: viewer insert unexpectedly succeeded';
  exception when insufficient_privilege then
    null;
  end;
end $$;

-- Inactive profile: no team read and no writes.
select set_config('request.jwt.claim.sub','10000000-0000-4000-8000-000000000004',true);
do $$
begin
  if (select count(*) from public.sourcing_opportunities) <> 0 then
    raise exception 'TEST FAILURE: inactive profile can read team opportunities';
  end if;
  begin
    insert into public.sourcing_opportunities (title) values ('CI forbidden inactive insert');
    raise exception 'TEST FAILURE: inactive profile insert unexpectedly succeeded';
  exception when insufficient_privilege then
    null;
  end;
end $$;

rollback;
