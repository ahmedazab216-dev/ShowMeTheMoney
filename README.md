# Show Me The Money — Global Trade Operations

A React + Vite workspace for worldwide buyer and supplier discovery, buyer qualification, RFQs, quote comparison, deal tracking, commission evidence, interactions, and follow-up tasks.

## Current architecture

- Frontend: React 18 + Vite 6.
- Data/auth: dedicated Supabase project `vjzjhvvuyxfgrwbmhdwe`.
- Database: PostgreSQL 17 with RLS enabled on the public business tables.
- Access roles: owner, admin, staff, viewer.
- Browser credentials: Supabase publishable key only. Never use a service-role or secret key in Vite.
- Region: Frankfurt (eu-central-1).

## Global operating scope

Show Me The Money is designed for worldwide trade intermediation: buyers, suppliers, sourcing opportunities, offers, requests, auctions, and clearance opportunities may originate in or target any country. There is no fixed origin country, destination region, or preferred trade corridor. Search and matching must remain geography-neutral unless a user explicitly adds a country, region, shipping lane, or other location filter for a particular opportunity.

## Workflows in the current workspace

1. Maintain buyer and supplier records from any country.
2. Capture buyer requests and request line items.
3. Record supplier quotations and quote line items.
4. Track deals and the related buyer/supplier/request/quote.
5. Record written commission terms and evidence.
6. Track interactions and tasks/follow-ups.
7. Use Supplier Match Center to rank potential suppliers against saved buyer-request line items using keyword overlap from supplier categories and notes. Match scores are discovery hints only, not supplier verification.

## Setup

1. Install Node.js 20+.
2. Copy `.env.example` to `.env.local`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to the project URL and publishable key.
4. Follow [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md) to bootstrap the first owner profile. The connected project currently has no Auth users or profiles, so first-time sign-in must be set up before testing.
5. Run `npm install`, then `npm run dev`.
6. Run `npm run build` before deployment.

## Safety boundaries

- The app does not send emails or WhatsApp messages.
- Prepare recipient lists and message drafts for review; external outreach requires explicit approval.
- No contract signing, commercial acceptance, financial commitment, or payment action is automated.
- The database blocks commission due/paid states until both-party agreement and trigger evidence are recorded.
- Do not store credentials, secret keys, customer exports, or private trade documents in the Git repository.

## Release status

This is an active development branch, not a production release. CI build and role-based acceptance tests must pass before deployment. See [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md) for owner bootstrap and [docs/ACCEPTANCE_TESTS.md](docs/ACCEPTANCE_TESTS.md) for the role-based test plan.
