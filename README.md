# Aytoman Global — Global Trade & Partnership Workspace

A worldwide business research, sourcing and trade-intermediation workspace. Tanzania is the company's operating base, not a geographic limit on the platform.

## Product scope
- Worldwide buyer and supplier records, RFQs, quotations and trade opportunities.
- Opportunity discovery, verification evidence and buyer-led matching.
- Global platform and institutional partnership research, applications and outreach history.
- Deals, written commission agreements, interactions and follow-up tasks.
- Institutional programme workflows, including Aqiqah, with institution-level data isolation.

## Technology and security
- Frontend: React 18 + Vite 6.
- Authentication and data: Supabase project `vjzjhvvuyxfgrwbmhdwe`.
- PostgreSQL Row Level Security (RLS) is required for every tenant-owned business record.
- Browser uses the Supabase publishable/anon key only. Never expose a service-role or secret key in Vite.
- Roles are assigned and controlled by the project owner; users cannot self-assign privileges.
- Platform records and directory listings do not imply official integration, endorsement or partnership.

## Global operating rules
- No country is preselected for buyers, suppliers or RFQ destinations.
- Origin and destination countries are explicit record data, not hard-coded operating restrictions.
- A platform is marked officially integrated only after written authorization or documented API/OAuth approval from that platform.
- Discovery scores are research aids, not proof of identity, ownership, stock availability or buyer intent.
- No outreach, contract acceptance, purchase, payment or commission is automated.
- Commission eligibility requires the agreed written terms and evidence of the contractual trigger.

## Local setup
1. Install Node.js 22+.
2. Copy `.env.example` to `.env.local`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` using publishable credentials only.
4. Run `npm install`, then `npm run dev`.
5. Run `npm run build` before deployment.

## Release status
Active development branch. Production readiness requires conflict-free integration, database migrations, tenant-isolation tests, role-based acceptance tests, security review, performance checks and a signed Android release. See `docs/ACCEPTANCE_TESTS.md` and `docs/ANDROID_RELEASE.md`.
