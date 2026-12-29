create or replace function public.refresh_opportunity_matches(p_opportunity_id uuid default null)
returns integer
language plpgsql
set search_path = ''
as $function$
declare v_count integer := 0;
begin
 if auth.uid() is null or not private.is_team_member() then
   raise exception 'Team access required' using errcode='42501';
 end if;
 with candidates as (
  select o.id opportunity_id,r.id rfq_id,ri.id rfq_item_id,
   (
    (case when o.category is not null and lower(concat_ws(' ',ri.product_name,ri.specifications)) like '%'||lower(o.category)||'%' then 30 else 0 end)+
    (case when o.brand is not null and lower(concat_ws(' ',ri.product_name,ri.specifications)) like '%'||lower(o.brand)||'%' then 10 else 0 end)+
    (case when r.destination_country is not null and lower(coalesce(o.destination_notes,'')) like '%'||lower(r.destination_country)||'%' then 10 else 0 end)+
    (case when o.quantity is not null and ri.quantity is not null and o.quantity>=ri.quantity then 5 else 0 end)+
    (case when o.unit is not null and ri.unit is not null and lower(o.unit)=lower(ri.unit) then 5 else 0 end)+
    (case when o.currency=r.currency then 5 else 0 end)+
    (case when o.unit_price is not null and ri.target_unit_price is not null and o.currency=r.currency and o.unit_price<=ri.target_unit_price then 10 else 0 end)+
    least(40,(
      select count(*)*8 from
       (select distinct token from regexp_split_to_table(lower(concat_ws(' ',o.title,o.description,o.category,o.brand,o.product_specs::text)),'[^a-z0-9]+') token where length(token)>2) ot
       join
       (select distinct token from regexp_split_to_table(lower(concat_ws(' ',ri.product_name,ri.specifications,r.title,r.description)),'[^a-z0-9]+') token where length(token)>2) rt using(token)
    ))
   )::numeric score,
   jsonb_build_array(
    case when o.category is not null and lower(concat_ws(' ',ri.product_name,ri.specifications)) like '%'||lower(o.category)||'%' then jsonb_build_object('factor','category','weight',30,'result','mentioned') end,
    case when o.brand is not null and lower(concat_ws(' ',ri.product_name,ri.specifications)) like '%'||lower(o.brand)||'%' then jsonb_build_object('factor','brand','weight',10,'result','mentioned') end,
    case when r.destination_country is not null and lower(coalesce(o.destination_notes,'')) like '%'||lower(r.destination_country)||'%' then jsonb_build_object('factor','destination_country','weight',10,'result','shipping_supported') end,
    case when o.quantity is not null and ri.quantity is not null and o.quantity>=ri.quantity then jsonb_build_object('factor','quantity','weight',5,'result','sufficient') end,
    case when o.unit is not null and ri.unit is not null and lower(o.unit)=lower(ri.unit) then jsonb_build_object('factor','unit','weight',5,'result','same_unit') end,
    case when o.currency=r.currency then jsonb_build_object('factor','currency','weight',5,'result','same_currency') end,
    case when o.unit_price is not null and ri.target_unit_price is not null and o.currency=r.currency and o.unit_price<=ri.target_unit_price then jsonb_build_object('factor','price','weight',10,'result','within_target') end
   ) base_reasons,
   (select coalesce(jsonb_agg(t.token),'[]'::jsonb) from (
      select distinct token from regexp_split_to_table(lower(concat_ws(' ',o.title,o.description,o.category,o.brand,o.product_specs::text)),'[^a-z0-9]+') token where length(token)>2
      intersect
      select distinct token from regexp_split_to_table(lower(concat_ws(' ',ri.product_name,ri.specifications,r.title,r.description)),'[^a-z0-9]+') token where length(token)>2
   ) t) matched_terms
  from public.sourcing_opportunities o
  join public.rfqs r on r.status not in ('cancelled','lost','won')
  join public.rfq_items ri on ri.rfq_id=r.id
  where (p_opportunity_id is null or o.id=p_opportunity_id)
   and o.opportunity_status not in ('rejected','expired','closed_lost')
   and (o.expires_at is null or o.expires_at>now())
 ), scored as (
  select opportunity_id,rfq_id,rfq_item_id,least(100,score) score,
   case when least(100,score)>=80 then 'high' when least(100,score)>=55 then 'medium' else 'low' end confidence_label,
   (select coalesce(jsonb_agg(x),'[]'::jsonb) from jsonb_array_elements(base_reasons) x where x <> 'null'::jsonb)
   || jsonb_build_array(
     jsonb_build_object('factor','keyword_overlap','result','shared_terms','terms',matched_terms),
     jsonb_build_object('factor','score_band','result',case when least(100,score)>=80 then 'high' when least(100,score)>=55 then 'medium' else 'low' end)
   ) match_reasons
  from candidates where score>=15
 ), upserted as (
  insert into public.opportunity_matches(opportunity_id,rfq_id,rfq_item_id,match_score,match_reasons,confidence_label,match_status)
  select opportunity_id,rfq_id,rfq_item_id,score,match_reasons,confidence_label,'suggested' from scored
  on conflict(opportunity_id,rfq_id,rfq_item_id) do update
   set match_score=excluded.match_score,match_reasons=excluded.match_reasons,confidence_label=excluded.confidence_label
   where public.opportunity_matches.match_status='suggested'
  returning 1
 ) select count(*) into v_count from upserted;
 return v_count;
end;
$function$;