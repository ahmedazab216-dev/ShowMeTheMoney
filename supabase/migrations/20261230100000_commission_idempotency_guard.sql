-- A deal represents one commission entitlement. Partial receipts are tracked on
-- that commission row; a second row for the same deal would double-count it.
-- Fail closed if historical duplicates exist so they can be reviewed manually.
do $$
declare
  duplicate_deal_count integer;
begin
  select count(*) into duplicate_deal_count
  from (
    select deal_id
    from public.commissions
    group by deal_id
    having count(*) > 1
  ) duplicates;

  if duplicate_deal_count > 0 then
    raise exception
      'Cannot enforce one commission per deal: % deal(s) already have multiple commission rows. Review and reconcile them before retrying.',
      duplicate_deal_count;
  end if;
end;
$$;

alter table public.commissions
  add constraint commissions_deal_id_key unique (deal_id);
