# Acceptance test plan — Show Me The Money

## Worldwide operating scope

- [ ] Create buyer and supplier records with countries from different world regions.
- [ ] Create RFQs and quotations whose origin and destination countries vary; no fixed trade corridor is assumed.
- [ ] Confirm buyer/supplier discovery and matching do not silently restrict results to a particular country or region.
- [ ] Confirm country, region, and shipping-lane filters are optional and apply only when explicitly selected for an opportunity.
- [ ] Confirm prices, currencies, units, and shipping terms can be recorded without assuming one local market.

Run these checks in a non-production test workspace after the first owner account is bootstrapped.

## Authentication and roles

- [ ] Owner can sign in, read all trade records, create and edit records, and delete records.
- [ ] Admin can read, create, edit and delete records according to the current database policies.
- [ ] Staff can read, create and edit records, but cannot delete records.
- [ ] Viewer can read records but cannot create, edit or delete.
- [ ] Inactive profiles cannot enter the workspace.
- [ ] A signed-in Auth user without an active profile sees the access-pending screen.
- [ ] A user cannot change their own role through the browser client.

## Core record flow

- [ ] Create a buyer and a supplier.
- [ ] Create a buyer request linked to the buyer.
- [ ] Add at least one request item to the RFQ.
- [ ] Add a supplier quote linked to the RFQ and supplier.
- [ ] Add quote line items and verify numeric fields.
- [ ] Create a deal linked to the buyer, supplier, RFQ and selected quote.
- [ ] Record an interaction linked to at least one business record.
- [ ] Create and complete a follow-up task.
- [ ] Search records, open record details, edit, and export the currently loaded/filtered rows as CSV.

## Supplier match center

- [ ] Add product categories to a supplier profile.
- [ ] Add an RFQ item with product name/specifications.
- [ ] Open Supplier Match Center and refresh results.
- [ ] Confirm shared-keyword matches appear and that no-match items are explained.
- [ ] Treat the displayed percentage as a keyword-overlap hint only, not a verified match or supplier certification.

## Global opportunity intake and matching\n\n- [ ] Create an opportunity with source name, URL/reference, type, product category, origin, quantity, unit, condition, currency and price.\n- [ ] Link an opportunity to an existing supplier and confirm supplier details remain in the supplier register.\n- [ ] Record expiry and verification status; confirm the opportunity is not treated as verified by default.\n- [ ] Attach evidence URLs and verification notes; confirm evidence does not automatically change verification status.\n- [ ] Create an RFQ and RFQ line item, then create a match suggestion linked to the opportunity and request.\n- [ ] Review/decline/convert match suggestions and preserve the decision history.\n- [ ] Confirm match scores are labelled as discovery hints and do not assert ownership, stock availability or supplier legitimacy.\n- [ ] Confirm opportunity deletion is owner/admin-only and RLS blocks inactive/non-team users.\n- [ ] Confirm expiry and status indexes support common pipeline views.\n\n## Commission safeguards

- [ ] Save a commission agreement with a valid percentage or fixed amount.
- [ ] Confirm the database blocks a due/paid commission if the terms are missing.
- [ ] Confirm the database blocks a due/paid commission if either party has not agreed.
- [ ] Confirm the database blocks a due/paid commission without a written agreement URL.
- [ ] Confirm the database blocks a due/paid commission without trigger timestamp and evidence URL.
- [ ] Confirm the commission terms belong to the same deal as the commission record.
- [ ] Record payment only after checking the agreed trigger and external payment evidence.

## External actions and privacy

- [ ] Confirm the app does not send email or WhatsApp messages.
- [ ] Confirm no contracts are signed and no prices/commissions are accepted automatically.
- [ ] Keep customer exports, private correspondence, identity documents, and supplier quotations out of the public Git repository.
- [ ] Use only the Supabase publishable key in browser environment variables. Never expose service-role or secret keys.

## Release gate

Do not call the application production-ready until:
1. The latest GitHub Actions build passes.
2. Owner, staff, and viewer acceptance checks pass against a test dataset.
3. RLS and commission trigger behavior are verified with real authenticated test accounts.
4. Mobile and desktop layouts are checked in a real browser.
5. Backup/restore and operational ownership are documented.
