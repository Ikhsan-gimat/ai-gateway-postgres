-- psql -v rid=R1 -v key=K1 -v offering=1 -v tin=2000 -v tout=1000 -f scripts/request.sql
\set ON_ERROR_STOP on
begin isolation level read committed;
-- Каждая команда gset требует ровно одну строку. Ошибка прерывает запуск psql -f.
select :'tin'::numeric as x, :'tout'::numeric as y
where :'tin'::numeric between 0 and 2147483647 and trunc(:'tin'::numeric)=:'tin'::numeric
  and :'tout'::numeric between 0 and 2147483647 and trunc(:'tout'::numeric)=:'tout'::numeric
  and btrim(:'rid') <> '' and length(:'rid') <= 128
\gset
select u.id as uid from public.api_keys k join public.users u on u.id=k.user_id
where k.key_identifier=:'key' and u.is_active for share of u
\gset
select id as kid from public.api_keys where user_id=:uid and key_identifier=:'key'
and deactivated_at is null for share
\gset
select o.model_id as mid, o.provider_id as pid, m.developer_id as did
from public.model_offerings o join public.models m on m.id=o.model_id where o.id=:'offering'::integer
\gset
select id as locked from public.developers where id=:did and is_active for share
\gset
select id as locked from public.models where id=:mid and developer_id=:did and is_active for share
\gset
select id as locked from public.providers where id=:pid and is_active for share
\gset
select id as oid from public.model_offerings where id=:'offering'::integer
and model_id=:mid and provider_id=:pid and is_active for share
\gset
select id as tid from public.tariffs where offering_id=:oid and valid_to is null for share
\gset
select id as locked from public.accounts where user_id=:uid for update
\gset
with moment as materialized (select clock_timestamp() as ts)
insert into public.requests(request_identifier,api_key_id,tariff_id,input_tokens,output_tokens,
    input_price_snapshot,output_price_snapshot,cost,created_at)
select :'rid', :kid, t.id, :x::integer, :y::integer, t.input_price, t.output_price,
    (:x * t.input_price + :y * t.output_price) * 0.000001, moment.ts
from public.tariffs t cross join moment
where t.id=:tid and t.offering_id=:oid and t.valid_from<=moment.ts
  and (t.valid_to is null or moment.ts<t.valid_to)
returning id as request_id,cost
\gset
commit;
\echo request_id=:request_id cost=:cost
