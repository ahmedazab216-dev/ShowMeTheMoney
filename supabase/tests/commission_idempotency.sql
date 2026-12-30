-- Runs only against the disposable local Supabase database created by CI.
\set ON_ERROR_STOP on
begin;

do $$
declare
  v_buyer_id uuid;
  v_deal_id uuid;
  v_other_deal_id uuid;
  v_terms_id uuid;
  v_deal_number bigint;
  v_commission_count integer;
begin
  insert into public.buyers (company_name)
  values ('CI commission idempotency buyer')
  returning id into v_buyer_id;

  select coalesce(max(deal_number), 0) + 1
    into v_deal_number
    from public.deals;

  insert into public.deals
    (deal_number, buyer_id, title, deal_currency, deal_value)
  values
    (v_deal_number, v_buyer_id, 'CI commission idempotency deal', 'USD', 1000)
  returning id into v_deal_id;

  insert into public.deals
    (deal_number, buyer_id, title, deal_currency, deal_value)
  values
    (v_deal_number + 1, v_buyer_id, 'CI second deal for terms isolation', 'USD', 500)
  returning id into v_other_deal_id;

  -- A commission must not become due until both parties have agreed.
  insert into public.commission_terms
    (deal_id, basis, rate, currency, trigger_event,
     agreed_by_buyer, agreed_by_supplier, written_agreement_url,
     trigger_occurred_at, trigger_evidence_url)
  values
    (v_deal_id, 'percentage', 5, 'USD', 'completed',
     false, true, null, null, null)
  returning id into v_terms_id;

  begin
    insert into public.commissions
      (deal_id, commission_terms_id, expected_amount, currency, status)
    values
      (v_deal_id, v_terms_id, 50, 'USD', 'due');
    raise exception 'TEST FAILURE: commission became due without both parties agreement';
  exception
    when raise_exception then
      if sqlerrm like 'TEST FAILURE:%' then raise; end if;
      if sqlerrm not like '%Both buyer and supplier%' then raise; end if;
  end;

  -- Agreement alone is insufficient: a written agreement and trigger evidence are required.
  update public.commission_terms
     set agreed_by_buyer = true,
         written_agreement_url = 'https://evidence.example.invalid/commission-agreement'
   where id = v_terms_id;

  begin
    insert into public.commissions
      (deal_id, commission_terms_id, expected_amount, currency, status)
    values
      (v_deal_id, v_terms_id, 50, 'USD', 'due');
    raise exception 'TEST FAILURE: commission became due without trigger evidence';
  exception
    when raise_exception then
      if sqlerrm like 'TEST FAILURE:%' then raise; end if;
      if sqlerrm not like '%trigger event and its evidence%' then raise; end if;
  end;

  update public.commission_terms
     set trigger_occurred_at = now(),
         trigger_evidence_url = 'https://evidence.example.invalid/commission-trigger'
   where id = v_terms_id;

  -- Terms cannot be reused across deals.
  begin
    insert into public.commissions
      (deal_id, commission_terms_id, expected_amount, currency, status)
    values
      (v_other_deal_id, v_terms_id, 25, 'USD', 'due');
    raise exception 'TEST FAILURE: commission accepted terms belonging to another deal';
  exception
    when raise_exception then
      if sqlerrm like 'TEST FAILURE:%' then raise; end if;
      if sqlerrm not like '%must exist and belong to the same deal%' then raise; end if;
  end;

  insert into public.commissions
    (deal_id, commission_terms_id, expected_amount, currency, status)
  values
    (v_deal_id, v_terms_id, 50, 'USD', 'due');

  -- A retried request must not create a second commission entitlement.
  begin
    insert into public.commissions
      (deal_id, commission_terms_id, expected_amount, currency, status)
    values
      (v_deal_id, v_terms_id, 50, 'USD', 'due');
    raise exception 'TEST FAILURE: duplicate commission row was accepted';
  exception
    when unique_violation then
      null;
  end;

  select count(*) into v_commission_count
  from public.commissions
  where deal_id = v_deal_id;

  if v_commission_count <> 1 then
    raise exception
      'TEST FAILURE: expected exactly one commission row for deal %, got %',
      v_deal_id, v_commission_count;
  end if;

  raise notice 'PASS: commission requires bilateral agreement and trigger evidence, terms are deal-bound, and retries are idempotent';
end
$$;

rollback;
