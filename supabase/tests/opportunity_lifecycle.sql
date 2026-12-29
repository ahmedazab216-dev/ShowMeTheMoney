-- Isolated integration test. Runs only against the disposable local Supabase database.
\set ON_ERROR_STOP on
begin;

do $$
declare
  v_opportunity_id uuid;
  v_cost_id uuid;
  v_total numeric;
  v_per_unit numeric;
  v_events integer;
begin
  insert into public.sourcing_opportunities
    (title, opportunity_type, currency, quantity, unit, opportunity_status, verification_status)
  values
    ('CI disposable opportunity lifecycle test', 'surplus', 'USD', 2, 'pallet', 'discovered', 'unverified')
  returning id into v_opportunity_id;

  -- The database must reject verification without both evidence URLs and both confirmation timestamps.
  begin
    update public.sourcing_opportunities
       set verification_status = 'verified'
     where id = v_opportunity_id;
    raise exception 'TEST FAILURE: verified opportunity accepted without evidence';
  exception
    when check_violation then
      null;
  end;

  -- With the required proof fields, the same record can be verified.
  update public.sourcing_opportunities
     set ownership_evidence_url = 'https://evidence.example.invalid/ownership',
         availability_evidence_url = 'https://evidence.example.invalid/availability',
         ownership_confirmed_at = now(),
         availability_confirmed_at = now(),
         verification_status = 'verified'
   where id = v_opportunity_id;

  if not exists (
    select 1 from public.sourcing_opportunities
     where id = v_opportunity_id
       and verification_status = 'verified'
       and verified_at is not null
       and last_checked_at is not null
  ) then
    raise exception 'TEST FAILURE: verified state metadata was not populated';
  end if;

  select count(*) into v_events
    from public.opportunity_verification_events
   where opportunity_id = v_opportunity_id and event_type = 'verified' and outcome = 'passed';
  if v_events <> 1 then
    raise exception 'TEST FAILURE: expected one server-side verification audit event, got %', v_events;
  end if;

  insert into public.opportunity_cost_estimates
    (opportunity_id, currency, quantity_in_scope, goods_cost, international_freight)
  values
    (v_opportunity_id, 'USD', 2, 10, 5)
  returning id, estimated_landed_total, estimated_landed_per_unit
       into v_cost_id, v_total, v_per_unit;

  if v_total <> 15 or v_per_unit <> 7.5 then
    raise exception 'TEST FAILURE: landed-cost generated values incorrect (total %, per unit %)', v_total, v_per_unit;
  end if;

  if not (
    (select relrowsecurity from pg_class where oid='public.sourcing_opportunities'::regclass)
    and
    (select relrowsecurity from pg_class where oid='public.opportunity_cost_estimates'::regclass)
  ) then
    raise exception 'TEST FAILURE: RLS is not enabled on opportunity tables';
  end if;

  raise notice 'PASS: opportunity insert, evidence guard, verified update, audit event, landed-cost calculation, and RLS checks';
end
$$;

rollback;
