# Global competitive landscape — Show Me The Money

Research snapshot: 29 December 2026. This is a feature and workflow benchmark, not an endorsement of competitors. Public product pages were reviewed; feature availability, prices and geographic access can change. Build original workflows and do not copy proprietary content, protected data or private platform listings.

## Platforms reviewed

| Platform | Primary model | Useful product patterns | What we should learn |
|---|---|---|---|
| [Alibaba.com](https://www.alibaba.com/) | Global B2B sourcing and RFQ | Structured buyer RFQs, supplier badges, third-party verification, one-to-one messaging, quote terms and order protection | Make RFQs structured; match on specs, quantity, price and destination; separate legal identity verification from actual capacity and stock proof. |
| [Global Sources](https://www.globalsources.com/) | Supplier discovery and sourcing | Independent business-registration checks, manufacturer status, business profiles, optional onsite capability assessments, O2O trade shows | Store evidence provenance and verification scope, not just a generic “verified” badge. |
| [Merkandi](https://merkandi.com/) | Wholesale surplus, clearance and liquidation | Lots, pallets and containers; stock condition; supplier reviews/blacklists; offer alerts; multilingual catalogue; CSV/XLS/XML import/export | Add lot manifests, condition grading, saved-search alerts, supplier risk notes and bulk catalogue ingestion. |
| [B-Stock](https://bstock.com/) | B2B returned/excess inventory auctions | Bid workflow, manifests, quick bid, shipping/distance filters, landed-cost visibility, buyer education and support | Prioritise manifest review, auction deadlines, bid audit trail and full landed-cost calculation before a buyer commits. |
| [GovPlanet / IronPlanet](https://www.govplanet.com/) | Used industrial and government surplus auctions | Independent inspection reports, pre-bid inspection information, auction scheduling, post-sale transport/finance coordination | Add inspection evidence, condition reports, inspection date, collection location and logistics handoff. |
| [IndiaMART](https://www.indiamart.com/) | Two-way B2B discovery and lead marketplace | Buyer/supplier discovery, behaviour-informed matching, buyer lead management, response tools, multilingual discovery | Improve lead qualification, response-time tracking and match explanations; do not rank by keywords alone. |

## Findings and recommended differentiators

1. **Trust must be multi-dimensional.** A company-registration check does not prove that a specific lot exists, belongs to the seller, remains available, or can be exported. Show separate supplier identity, ownership, availability, condition and logistics evidence, each with its own date and reviewer.
2. **Match quality must be explainable.** Explain category, brand, technical specs, quantity, unit, destination, delivery window, price and shared terms. A score is a prioritisation hint, not a probability that a deal will close.
3. **Compare the actual landed cost.** Compare lot price plus inland transport, export handling, freight, insurance, duties/taxes and local delivery. Preserve the currency and source of each estimate and clearly mark estimates versus confirmed quotes.
4. **Auction lots need a clock and a manifest.** Capture closing time/time zone, bid increment, buyer premium, deposit, inspection window, collection deadline, lot manifest and cancellation/extension rules.
5. **Treat every offer as time-sensitive.** Last-confirmed time, expiry, available quantity and next verification date should be visible; automatically flag stale stock and price confirmations.
6. **Make sourcing proactive.** Saved buyer requirements, alerts, feed/API ingestion, deduplication and source health should create a queue of new opportunities; never scrape login-only, paywalled or prohibited sources.
7. **Help buyers act, not just browse.** Quote comparison, supplier response SLA, negotiation timeline, document checklist, logistics handoff and post-deal outcomes complete the workflow.
8. **Support cross-border users.** Multilingual product normalization, unit/currency conversion, country-specific shipping terms and export-document checklists matter for international sourcing.

## Prioritised roadmap

### P0 — build now
- Total landed-cost estimate and side-by-side comparison for each opportunity.
- Auction closing time, time zone, bid increment, buyer premium and collection deadline.
- Evidence freshness and automatic “recheck required” flags.
- Saved buyer search / RFQ alerts and match notification preferences.

### P1 — next
- Lot manifests with line items, condition grades, photos and quantity reconciliation.
- Supplier response-time and quote-comparison workspace.
- Import/export CSV/XLSX templates and bulk listing ingestion with validation.
- Logistics handoff milestones and document checklist.

### P2 — after stable core and legal review
- Licensed/partner APIs for selected auction, liquidation and wholesale sources.
- Multilingual semantic matching and product/specification normalization.
- External inspection-provider integrations and risk signals.
- Buyer education and assisted sourcing workflows.

## Initial implementation decision

Start with a **landed-cost estimate and comparison** attached to an opportunity. This is high value for international buyers, improves price comparability, and can be delivered without pretending to provide escrow, payments, customs brokerage or guaranteed freight rates. Store each estimate as a dated scenario, preserve component currency and provenance, and label unconfirmed figures as estimates.

## Sources reviewed

- Alibaba Buyer Central — sourcing, supplier assessment, Trade Assurance and RFQ: https://buyer.alibaba.com/page/HowItWorks/Page.html
- Alibaba RFQ Marketplace: https://seller.alibaba.com/rfq
- Global Sources — supplier verification processes: https://www.globalsources.com/corporate/en/source/
- Merkandi — buyer FAQ and wholesale stock types: https://merkandi.com/faq-category/4
- Merkandi — seller tools, multilingual listings and catalogue import/export: https://merkandi.com/for-sellers
- B-Stock — platform workflow and 2026 feature discussion (Quick Bid, manifests, total landed cost, distance filters): https://www.youtube.com/watch?v=eCTvp3MT538
- GovPlanet — inspection reports and auction process: https://www.govplanet.com/jsp/s/howto/howtoBuy.html
- IndiaMART — FY2025–26 annual report, AI-driven matchmaking and lead management: https://investor.indiamart.com/files/IndiaMART_IR_2025-26_Web_upload.pdf
- VML — Future Buyer Report 2026: https://www.vml.com/insight/the-future-buyer-report-b2b-2026
