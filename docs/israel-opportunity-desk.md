# Israel Opportunity Desk — Implementation Blueprint

## Purpose
Create an internal, authenticated operations desk for qualifying civilian Israeli buyer demand and public procurement opportunities, sourcing compliant suppliers internationally, comparing offers, recording introductions, and tracking written commission agreements through completion.

This is an internal CRM workflow. It does not automatically contact buyers, tender authorities, suppliers, or share personal data.

## Scope
Initial civilian categories:
- Wholesale food and food ingredients
- Civilian medical consumables and approved medical supplies
- Civilian emergency shelters, tents, and relief equipment
- Commercial refrigeration, cold storage, and related equipment
- Household and commercial appliances
- Civilian industrial machinery and spare parts

Exclude weapons, ammunition, military equipment, and military/security procurement. Escalate ambiguous end-use or restricted-party concerns for compliance review.

## Existing implementation found
The current application already has modules/tables for:
- `discovery_demand_signals`: raw public demand/tender signals
- `discovery_sources`: source registry, including a go4WorldBusiness demand source
- `buyers`, `rfqs`, `rfq_items`: qualified buyer and request records
- `suppliers`, `supplier_quotes`, `quote_items`: supplier qualification and quote comparison
- `sourcing_opportunities`, `opportunity_matches`, `opportunity_verification_events`
- `deals`, `commission_terms`, `commissions`: deal and commission lifecycle
- `interactions`, `tasks`: contact history and follow-up

Do not create duplicate buyer, supplier, RFQ, quote, deal, or commission tables.

## Current data snapshot (2026-12-30)
- 14 discovery sources are registered.
- Three raw demand signals are stored; only one is an Israel lead: a public listing for 500 Ninja grill/air-fryer units, published 2026-09-22. Its status is `unreviewed`; the buyer's current need, identity, authority, and payment capacity have not been independently confirmed.
- There are currently 0 buyer records, 0 RFQs, 0 supplier quotes, 0 deals, 0 commission terms, and 0 commission records. One supplier record exists.
- Therefore, no Israeli buyer demand is currently qualified, no supplier shortlist exists for the Israel lead, and no commission is agreed or earned.
- `discovery_demand_signals` is not currently exposed as a navigation page in the UI.

## Desk workflow
1. **Capture** — record source URL, source name, source reference, published date, destination country, category, product, quantity, specifications, deadline, and whether the notice is a public tender or private buyer RFQ.
2. **Triage** — assign a category, civilian end-use check, urgency, deadline, source quality, and eligibility flags. Do not infer urgency from conflict or headlines.
3. **Verify buyer/request** — record the latest verification time, buyer identity/business registration evidence, buying authority, current demand confirmation, exact specifications, quantity, delivery destination, budget/target price, payment instrument, and required-by date.
4. **Qualify** — only after evidence is reviewed, create or link a `buyers` record and an `rfqs` record. Preserve the original public signal and its source provenance.
5. **Source suppliers** — seek at least three qualified suppliers where practical. Verify legal identity, manufacturing/export authority, stock or production capacity, certifications, quality evidence, sanctions/restricted-party/end-use concerns, export eligibility, and references.
6. **Compare** — record written supplier quotations with currency, Incoterm, price validity, MOQ, lead time, freight, insurance, payment terms, and supporting documents. Build landed-cost scenarios with stated assumptions and confidence.
7. **Introduce** — record buyer and supplier consent before sharing contact details or buyer-specific requirements. Log the introduction and timestamp.
8. **Commission agreement** — record the written agreement, basis (percentage/fixed/tiered), calculation base, currency, parties' explicit agreement, trigger event, exclusions, and evidence URL. No commission is represented as due until the database's evidence controls are satisfied.
9. **Close and audit** — track shipment/delivery/payment/completion evidence, commission due/invoiced/paid state, disputes, and a full interaction/task history.

## Recommended fields for an Israel desk layer
Prefer a narrowly scoped extension to raw demand-signal metadata or a dedicated one-to-one qualification record only after reviewing the existing migration history and all dependent code:
- `destination_country` (ISO country code; default filter IL)
- `opportunity_category` (controlled civilian category)
- `opportunity_kind` (private_buyer_request / public_tender)
- `deadline_at`
- `urgency_level` (low / normal / high / urgent; evidence-based)
- `buyer_verification_status` (unverified / pending / verified / rejected)
- `buyer_last_confirmed_at`
- `buyer_confirmation_evidence_url`
- `eligibility_status` and `eligibility_notes`
- `last_reviewed_at`, `reviewed_by`
- `qualification_status` (new / researching / awaiting_buyer_confirmation / qualified / sourcing / matched / introduced / converted / rejected / expired)

Do not add these blindly to production. First check existing columns, migration files, database functions/triggers, frontend form serialization, and RLS. Keep raw public signal status separate from buyer verification and deal status.

## UI
Add an authenticated navigation entry named **Israel Opportunity Desk** with:
- summary counts by qualification stage and category
- filters for category, deadline, urgency, source, and qualification status
- a review queue for unverified/awaiting-confirmation signals
- detail panel showing source provenance and last checked timestamp
- buyer-confirmation checklist
- supplier shortlist (target 3+) and side-by-side quote comparison
- landed-cost comparison
- introduction consent gate
- written commission agreement and commission lifecycle
- follow-up tasks and audit trail

All displayed public-source leads must be labelled as unverified until independently confirmed. Show the original source link, publication date, and last verification time.

## Security and commercial controls
- Keep all desk records behind the existing authenticated team RLS model; no public exposure.
- Do not broaden RLS or grant anonymous access.
- Never scrape restricted/login-only content or bypass platform access controls; use public notices or authorized feeds/APIs.
- Do not automatically send messages, submit bids, share buyer personal data, reserve stock, place orders, pay deposits, or make binding commitments.
- Do not assume broker commissions are permitted for public tenders. Check tender terms, procurement rules, conflict-of-interest restrictions, local licensing, and applicable law before any commission arrangement.
- Obtain explicit consent before introducing parties or sharing non-public buyer requirements/contact information.
- Do not create fictitious buyers, RFQs, supplier quotes, confirmations, or transaction values.

## Implementation sequence
1. Complete schema, migration, trigger, RLS, and frontend audit.
2. Design the minimum additive data model and migration; preserve existing records.
3. Build the desk UI and read-only review queue first.
4. Add guarded qualification and supplier comparison workflows.
5. Test role access, audit trail, stale leads, expired tenders, consent gates, and commission evidence controls.
6. Deploy only after CI and database checks pass.
