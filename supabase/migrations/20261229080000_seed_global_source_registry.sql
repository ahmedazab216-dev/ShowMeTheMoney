-- Seed the monitored-source registry with known public B2B sourcing venues.
-- These are manual review sources, not scraped feeds; no login-gated data is collected.
insert into public.discovery_sources
  (source_name,source_url,source_type,discovery_method,countries,categories,enabled,trust_level,last_result)
select v.source_name,v.source_url,v.source_type,'manual',v.countries,v.categories,true,'unrated',
       'Public source registered for manual review; supplier, ownership and stock evidence must be checked independently.'
from (values
 ('B-Stock Auctions','https://bstock.com/auctions/','liquidation',array['United States','Canada','Europe','United Kingdom','Asia']::text[],array['returns','overstock','liquidation']::text[]),
 ('Merkandi Wholesale','https://merkandi.com/','liquidation',array['Global']::text[],array['surplus','clearance','returns','wholesale']::text[]),
 ('Alibaba RFQ & Suppliers','https://www.alibaba.com/','marketplace',array['Global']::text[],array['manufacturing','wholesale','RFQ']::text[]),
 ('Global Sources','https://www.globalsources.com/','manufacturer',array['Global']::text[],array['manufacturers','electronics','home appliances','industrial']::text[]),
 ('GovPlanet Auctions','https://www.govplanet.com/','auction',array['United States','Global buyers']::text[],array['equipment','vehicles','industrial assets']::text[]),
 ('IndiaMART','https://www.indiamart.com/','marketplace',array['India','Global buyers']::text[],array['wholesale','manufacturers','RFQ']::text[])
) as v(source_name,source_url,source_type,countries,categories)
where not exists (
  select 1 from public.discovery_sources d where lower(d.source_url)=lower(v.source_url)
);