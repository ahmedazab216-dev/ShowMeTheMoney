# Isolated PostgreSQL integration tests

The `database-integration` GitHub Actions job starts a disposable Supabase local stack
inside the GitHub-hosted runner. It bootstraps only the minimum pre-existing CRM schema
needed by this repository's migrations, applies each migration in timestamp order, and
runs `supabase/tests/opportunity_lifecycle.sql`.

The lifecycle test checks opportunity insertion, rejection of verification without
ownership and availability evidence, successful verification with both proofs and
confirmation timestamps, server-side verification audit logging, landed-cost generated
totals, and RLS enablement.

The database stack is stopped with `supabase stop --no-backup` even when a prior step
fails. This workflow does not read or connect to production Supabase credentials.
