# Show Me The Money — Trade CRM

React + Vite workspace for buyer/supplier management, RFQs, deals, commissions and tasks. Uses the dedicated Supabase project `vjzjhvvuyxfgrwbmhdwe` with a publishable key only.

## Setup
1. Install Node.js 20+.
2. Copy `.env.example` to `.env.local`.
3. Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (publishable key only; never use a service-role/secret key in the browser).
4. Run `npm install`, then `npm run dev`.
5. Run `npm run build` before deployment.

Initial frontend integration; not yet a verified production release. Detailed screens for quote items and interactions remain on the next iteration.