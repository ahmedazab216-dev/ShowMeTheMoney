create index if not exists idx_sourcing_opportunities_source_ref on public.sourcing_opportunities(discovery_source_id,source_reference);
create index if not exists idx_discovery_sources_enabled_method on public.discovery_sources(enabled,discovery_method);
create index if not exists idx_opportunity_matches_score on public.opportunity_matches(match_score desc);
create index if not exists idx_opportunity_verification_events_type on public.opportunity_verification_events(event_type,performed_at desc);
