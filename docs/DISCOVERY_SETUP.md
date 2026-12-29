# Global opportunity discovery

## Add a source

In the workspace, open **Discovery sources** and add a source record:

- Source type: RSS for feeds.
- Discovery method: RSS.
- Source URL: a public HTTPS RSS or Atom feed.
- Countries and categories: optional tags for the source register.
- Trust level: starts unrated; only promote after reviewing the publisher.

Use sources that explicitly publish commercial stock, liquidation, clearance or auction opportunities. News feeds are not a substitute for a stock offer.

## What the importer does

The authenticated Edge Function:
- Reads enabled RSS sources.
- Supports RSS and Atom entries.
- Allows a small number of HTTPS redirects while revalidating the destination.
- Rejects local/private hostnames and non-HTTPS feeds.
- Limits each feed response to 2 MB and 30 entries per run.
- Avoids duplicate imports using the source ID and source reference.
- Creates opportunities as **unverified** and **discovered**.
- Records per-source run status and errors.

The importer does not verify the seller, stock, ownership, price or shipping promise. A human must obtain evidence and complete the verification checklist before negotiating.

## Daily schedule

GitHub Actions runs the discovery job daily at 04:17 UTC (07:17 in Tanzania). It is intentionally inactive until the owner configures a shared scheduler secret:

1. Create a strong random value in a password manager.
2. Add it to Supabase Dashboard → Edge Functions → Secrets as `DISCOVERY_CRON_SECRET`.
3. Add the same value to GitHub repository → Settings → Secrets and variables → Actions as `DISCOVERY_CRON_SECRET`.
4. Add the project's Supabase anon key as GitHub Actions secret `SUPABASE_ANON_KEY`.

The Edge Function uses its server-side Supabase service-role environment only after validating the shared secret. The service-role key is never placed in GitHub or the browser.

## Current coverage and future connectors

The first working connector is generic RSS/Atom. Sources that require login, anti-bot challenges, paid subscriptions, API credentials or partner contracts are not scraped. Add dedicated API/partner connectors only after obtaining permitted access and credentials. Auction closing-time alerts, buyer discovery, source-specific parsers and scheduled matching should be added as separate connectors rather than relying on fragile HTML scraping.
