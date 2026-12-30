# AUTOMAN WORLD TO WORLD — Global Business Platform

A worldwide business research and trade-intermediation workspace for buyers, RFQs, suppliers, manufacturers, commission agencies, sourcing opportunities, deals, communications, partnerships and community programmes. Tanzania is the company's operating base, not a geographic limit on the platform.

## First-release workspaces
- Buyer research, buyer profiles, RFQs and request line items.
- Supplier, factory and manufacturer profiles, verification evidence and supplier quotes.
- Global stock, surplus, clearance, liquidation, auction and urgent buyer opportunities.
- Deals, written commission terms, commissions, interactions and follow-up tasks.
- Global Partnerships: platform/company applications, outbound messages, inbound replies, application status and follow-up history.
- East Africa community programmes: Qurbani, Aqiqah, livestock, water wells, mosques and community facilities.
- Aqiqah Institution Pipeline: worldwide charity and Islamic institution prospecting, evidence-based Tanzania/Africa classification, supplier qualification requirements, and linked outbound/inbound email history.
- Centralized discovery sources and demand signals with source links and review status to support deduplication and audit history.

## Technology
React + Vite frontend with Supabase authentication and PostgreSQL. The browser uses only the Supabase publishable/anon key.

## Setup
1. Install Node.js 20+.
2. Copy `.env.example` to `.env.local`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (publishable key only; never use a service-role/secret key in the browser).
4. Run `npm install`, then `npm run dev`.
5. Run `npm run build` before deployment.

## Operational boundaries
- The platform records outreach and message history. Automatic sending/inbox monitoring requires the relevant external account connector and permissions. The Aqiqah institution register can store verified email/thread IDs and message history; it does not itself synchronize Gmail until a connector workflow is implemented and tested.
- Discovery scores are hints, not proof of supplier identity, stock ownership, availability or buyer intent.
- AUTOMAN's brokerage model prioritizes written commission terms and buyer/supplier introductions without assuming inventory ownership or funding obligations.
- Community programme coordination is a dedicated service area; it does not constrain the geographic scope of the commercial platform.

## Release status
This is an in-development release candidate. Frontend build, authenticated role tests, security review and production release verification are required before launch.
