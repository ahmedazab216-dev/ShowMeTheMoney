-- RLS does not protect TRUNCATE. Remove anonymous table access and
-- remove non-row-level privileges from signed-in application users.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public FROM authenticated;

-- Some trigger functions are introduced by later migrations. Revoke only
-- functions that already exist so a clean local migration replay is valid.
DO $$
DECLARE
  v_signature text;
BEGIN
  FOREACH v_signature IN ARRAY ARRAY[
    'public.set_updated_at()',
    'public.set_sourcing_opportunities_updated_at()',
    'public.enforce_supplier_verification_evidence()',
    'public.enforce_opportunity_verification_evidence()',
    'public.log_verification_status_change()'
  ] LOOP
    IF to_regprocedure(v_signature) IS NOT NULL THEN
      EXECUTE format(
        'REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon, authenticated, service_role',
        v_signature
      );
    END IF;
  END LOOP;
END
$$;
