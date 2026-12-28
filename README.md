# Show Me The Money — Global Trade Operations

A React + Vite workspace for worldwide buyer and supplier discovery, buyer qualification, RFQs, quote comparison, deal tracking, commission evidence, interactions and follow-up tasks.

## Architecture

- Frontend: React 18 + Vite 6.
- Data/auth: Supabase project `vjzjhvvuyxfgrwbmhdwe`.
- Database: PostgreSQL with Row Level Security (RLS).
- Access roles: owner, admin, staff, viewer.
- Browser credentials: publishable key only. Never expose a Supabase secret or service-role key in Vite.
- Geography: global; no fixed origin or destination corridor.

## Global Opportunity Engine

- Capture new offers, surplus, clearance, liquidation and auction lots.
- Link every opportunity to an existing supplier, discovery source, RFQ and deal when applicable.
- Score opportunity-to-RFQ matches using text overlap, category, brand, destination, quantity, unit and same-currency price fit. Scores are triage confidence, not guarantees.
- Keep supplier identity, ownership evidence, stock availability evidence and review history separate from match confidence.
- Maintain a source registry. RSS discovery is performed on demand by the authenticated `discover-opportunities` Edge Function. Only HTTPS RSS sources are fetched; every imported listing remains unverified until a human checks it.
- Convert qualified matches into the existing deal and commission workflow; no outreach, contract acceptance or payment is automated.

## Existing trade workflow

1. Maintain buyer and supplier records.
2. Capture buyer requests and line items.
3. Record supplier quotations and quote items.
4. Capture and verify global sourcing opportunities.
5. Review opportunity-to-RFQ matches and introduce selected opportunities.
6. Track negotiations and deals.
7. Record both parties' written commission terms and trigger evidence.
8. Track interactions and follow-up tasks.

## Local setup

1. Install Node.js 22+.
2. Copy `.env.example` to `.env.local`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` to the project URL and publishable key.
4. Sign in using the owner account already provisioned in Supabase Auth and the active `profiles` record.
5. Run `npm install`, then `npm run dev`.
6. Run `npm run build` before deployment.

## Security boundaries

- No service-role or secret key in the browser bundle.
- RLS remains enabled on the business tables.
- RSS feed fetching is restricted to HTTPS and rejects local/private hostnames.
- External supplier outreach requires human review; this app does not send emails or WhatsApp messages.
- No commercial acceptance, contract signing, purchase, or payment is automated.
- Match confidence never replaces supplier due diligence.

## Web and Android release plan

The web workspace is the primary application. Android packaging will use Capacitor with the same web application, an Android application ID, versioned APK/AAB builds and a protected signing key. Before a Google Play test release, verify authentication, role-based access, RLS, Android navigation, privacy policy and Data safety disclosures, signing-key custody, Play Console requirements and upgrade behavior. Play publication is not complete until a signed AAB is uploaded and the test track is verified in Play Console.

## Release status

This is an active development branch, not a production release. CI and authenticated role-based acceptance tests must pass before deployment. See [docs/OWNER_SETUP.md](docs/OWNER_SETUP.md), [docs/DISCOVERY_SETUP.md](docs/DISCOVERY_SETUP.md), [docs/ANDROID_RELEASE.md](docs/ANDROID_RELEASE.md) and [docs/ACCEPTANCE_TESTS.md](docs/ACCEPTANCE_TESTS.md).
