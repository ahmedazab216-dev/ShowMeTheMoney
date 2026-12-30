-- Enforce evidence requirements in PostgreSQL and audit status transitions server-side.
create or replace function public.enforce_supplier_verification_evidence()
returns trigger language plpgsql security invoker set search_path=''
as $$
begin
 if new.verification_status='verified' and (
   nullif(btrim(coalesce(new.registration_evidence_url,'')),'') is null or
   nullif(btrim(coalesce(new.identity_evidence_url,'')),'') is null
 ) then
   raise exception 'Supplier verification requires business registration and identity evidence.' using errcode='23514';
 end if;
 if new.verification_status='verified' then
   new.verified_by := auth.uid(); new.verified_at := coalesce(new.verified_at,now()); new.last_checked_at := now();
 else
   new.verified_by := null; new.verified_at := null;
 end if;
 return new;
end;
$$;

create or replace function public.enforce_opportunity_verification_evidence()
returns trigger language plpgsql security invoker set search_path=''
as $$
begin
 if new.verification_status='verified' and (
   nullif(btrim(coalesce(new.ownership_evidence_url,'')),'') is null or
   nullif(btrim(coalesce(new.availability_evidence_url,'')),'') is null or
   new.ownership_confirmed_at is null or new.availability_confirmed_at is null
 ) then
   raise exception 'Opportunity verification requires ownership proof, availability proof and both confirmation dates.' using errcode='23514';
 end if;
 if new.verification_status='verified' then
   new.verified_by := auth.uid(); new.verified_at := coalesce(new.verified_at,now()); new.last_checked_at := now();
 else
   new.verified_by := null; new.verified_at := null;
 end if;
 return new;
end;
$$;

create or replace function public.log_verification_status_change()
returns trigger language plpgsql security invoker set search_path=''
as $$
declare v_type text; v_outcome text; v_evidence text; v_notes text;
begin
 if tg_op='UPDATE' and old.verification_status is not distinct from new.verification_status then return new; end if;
 if tg_op='INSERT' and new.verification_status='unverified' then return new; end if;
 if tg_table_name='suppliers' then
   v_type := case new.verification_status when 'verified' then 'verified' when 'rejected' then 'rejected' else 'recheck' end;
   v_outcome := case new.verification_status when 'verified' then 'passed' when 'rejected' then 'failed' else 'pending' end;
   v_evidence := coalesce(new.registration_evidence_url,new.identity_evidence_url); v_notes := new.verification_notes;
   insert into public.opportunity_verification_events(supplier_id,event_type,outcome,evidence_url,notes,performed_by)
   values(new.id,v_type,v_outcome,v_evidence,v_notes,auth.uid());
 else
   v_type := case new.verification_status when 'verified' then 'verified' when 'rejected' then 'rejected' when 'evidence_pending' then 'ownership_evidence_received' when 'contacted' then 'supplier_contacted' else 'recheck' end;
   v_outcome := case new.verification_status when 'verified' then 'passed' when 'rejected' then 'failed' when 'evidence_pending' then 'needs_more_evidence' else 'pending' end;
   v_evidence := coalesce(new.ownership_evidence_url,new.availability_evidence_url); v_notes := new.verification_notes;
   insert into public.opportunity_verification_events(opportunity_id,event_type,outcome,evidence_url,notes,performed_by)
   values(new.id,v_type,v_outcome,v_evidence,v_notes,auth.uid());
 end if;
 return new;
end;
$$;

drop trigger if exists supplier_verification_evidence_guard on public.suppliers;
create trigger supplier_verification_evidence_guard before insert or update of verification_status,registration_evidence_url,identity_evidence_url on public.suppliers for each row execute function public.enforce_supplier_verification_evidence();
drop trigger if exists opportunity_verification_evidence_guard on public.sourcing_opportunities;
create trigger opportunity_verification_evidence_guard before insert or update of verification_status,ownership_evidence_url,availability_evidence_url,ownership_confirmed_at,availability_confirmed_at on public.sourcing_opportunities for each row execute function public.enforce_opportunity_verification_evidence();
drop trigger if exists supplier_verification_audit on public.suppliers;
create trigger supplier_verification_audit after insert or update of verification_status on public.suppliers for each row execute function public.log_verification_status_change();
drop trigger if exists opportunity_verification_audit on public.sourcing_opportunities;
create trigger opportunity_verification_audit after insert or update of verification_status on public.sourcing_opportunities for each row execute function public.log_verification_status_change();
