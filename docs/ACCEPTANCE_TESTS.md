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

## Global opportunity intake and matching

- [ ] Create an opportunity with source name, URL/reference, type, product category, origin, quantity, unit, condition, currency and price.
- [ ] Link an opportunity to an existing supplier and confirm supplier details remain in the supplier register.
- [ ] Record expiry and verification status; confirm the opportunity is not treated as verified by default.
- [ ] Add an RSS source using HTTPS, run discovery, and verify duplicate feed entries are not re-imported.
- [ ] Confirm non-HTTPS and local/private feed hosts are rejected.
- [ ] Create an RFQ and RFQ line item, then run the opportunity-to-RFQ matching RPC.
- [ ] Verify score reasons cover keyword overlap, category, brand, destination, quantity, unit and same-currency price.
- [ ] Confirm the confidence label is separate from supplier verification status.
- [ ] Review, introduce, decline and convert match suggestions; verify reviewed decisions are not overwritten by recalculation.
- [ ] Create a negotiation deal from a matched opportunity and confirm opportunity, RFQ, buyer and supplier links.
- [ ] Confirm opportunity deletion is owner/admin-only and RLS blocks inactive/non-team users.
- [ ] Confirm expiry and status indexes support common pipeline views.

## Supplier and opportunity verification

- [ ] A supplier cannot be marked verified without business registration and identity evidence URLs.
- [ ] An opportunity cannot be marked verified without ownership proof, availability proof and both confirmation dates.
- [ ] Every verification status save writes an event record with actor, timestamp, evidence and notes.
- [ ] Record identity, stock availability, ownership, price confirmation, rejection and recheck outcomes.
- [ ] Confirm a match score never upgrades supplier or opportunity verification status.
- [ ] Recheck expired or stale evidence before negotiation or reservation.

## Daily discovery scheduler

- [ ] Configure the same random scheduler secret in Supabase Edge Function secrets and GitHub Actions secrets.
- [ ] Confirm the scheduled workflow runs daily at 07:17 Tanzania time.
- [ ] Confirm an unauthenticated request without the scheduler secret is rejected.
- [ ] Confirm imported records are unverified and require human review.
- [ ] Confirm a feed failure is recorded against the source and does not stop other feeds.

## Multi-organization tenancy and isolation

- [ ] Create two organizations with separate owners and active memberships.
- [ ] Confirm each owner sees only records belonging to the active organization.
- [ ] Confirm switching organizations updates the active organization and reloads all dashboard counts, tables, matches and follow-ups.
- [ ] Confirm viewers can read their active organization's records but cannot create, edit or delete.
- [ ] Confirm staff can create and edit but cannot delete.
- [ ] Confirm organization owners/admins can manage memberships only inside their active organization.
- [ ] Confirm a user with memberships in multiple organizations can switch without combining their records.
- [ ] Confirm a user without an active membership cannot enter the workspace.
- [ ] Confirm suspended organizations and memberships cannot be selected or accessed.
- [ ] Confirm inserts receive the active organization ID by database default.
- [ ] Confirm cross-organization foreign-key references are rejected.
- [ ] Confirm records cannot be moved between organizations by editing organization_id.
- [ ] Confirm profile details are visible only to the user and members of the same organization.
- [ ] Confirm organization membership changes do not allow users to self-assign owner/admin roles.

## Global geography and currencies

- [ ] Create buyers and suppliers in multiple regions without any preselected country.
- [ ] Create RFQs with destinations on different continents.
- [ ] Confirm country fields accept all country names or ISO 3166-1 codes.
- [ ] Confirm currency fields accept three-letter ISO 4217 codes beyond the initial Tanzania/East Africa set.
- [ ] Confirm existing historic Tanzania/China records remain unchanged while new records have no regional default.

## Official platform integration approval

- [ ] Register a platform or institution without implying partnership or API access.
- [ ] Confirm application approval and official technical integration status are separate fields.
- [ ] Confirm the database rejects `approved`, `credentials_pending` or `connected` integration states without an approval reference and approval date.
- [ ] Confirm `connected` additionally requires a documented integration method.
- [ ] Confirm outreach messages and replies do not automatically mark a platform as integrated.
- [ ] Record the approval reference, date, verification actor and method before activating any connector.

## Commission safeguards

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
3. RLS, organization isolation, cross-organization references, and commission trigger behavior are verified with real authenticated test accounts.
4. Mobile and desktop layouts are checked in a real browser.
5. Backup/restore and operational ownership are documented.
