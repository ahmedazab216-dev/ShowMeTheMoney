-- RLS does not protect TRUNCATE. Remove anonymous table access and
-- remove non-row-level privileges from signed-in application users.
REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM anon;
REVOKE TRUNCATE, REFERENCES, TRIGGER ON ALL TABLES IN SCHEMA public FROM authenticated;

-- These are trigger-only functions. Their triggers continue to invoke them;
-- clients must not be able to call them as RPC functions.
REVOKE ALL ON FUNCTION public.set_updated_at() FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.set_sourcing_opportunities_updated_at() FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.enforce_supplier_verification_evidence() FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.enforce_opportunity_verification_evidence() FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION public.log_verification_status_change() FROM PUBLIC, anon, authenticated, service_role;
