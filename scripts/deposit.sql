-- psql -v account_id=1 -v amount=10 -f scripts/deposit.sql
\set ON_ERROR_STOP on
begin isolation level read committed;
select u.id as owner_id from public.users u join public.accounts a on a.user_id=u.id
where a.id=:'account_id'::integer and u.is_active for share of u
\gset
with paid as (
    update public.accounts a set balance=a.balance + :'amount'::numeric
    where a.id=:'account_id'::integer and a.user_id=:owner_id
      and :'amount'::numeric > 0 and :'amount'::numeric < 1000000000000000000
      and :'amount'::numeric = trunc(:'amount'::numeric,12)
    returning a.id, a.balance
), recorded as (
    insert into public.deposits(account_id,amount,created_at)
    select id, :'amount'::numeric, clock_timestamp() from paid returning id
)
select recorded.id as deposit_id, paid.balance as new_balance from recorded cross join paid
\gset
commit;
\echo deposit_id=:deposit_id balance=:new_balance
