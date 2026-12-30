-- Runs only against the disposable local Supabase database created by CI.
\\set ON_ERROR_STOP on
begin;

do $$
declare
  v_buyer_id uuid;
  v_deal_id uuid;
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

  insert into public.commission_terms
    (deal_id, basis, rate, currency, trigger_event,
     agreed_by_buyer, agreed_by_supplier, written_agreement_url,
     trigger_occurred_at, trigger_evidence_url)
  values
    (v_deal_id, 'percentage', 5, 'USD', 'completed',
     true, true,
     'https://evidence.example.invalid/commission-agreement',
     now(),
     'https://evidence.example.invalid/commission-trigger')
  returning id into v_terms_id;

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

  raise notice 'PASS: commission creation is idempotent per deal';
end
$$;

rollback;
