-- Compare the actual mix of input and output tokens. Include inactive offerings.
with usage as (
    select provider, count(*) as requests, sum(total_tokens) as tokens,
           sum(cost) as spend
    from public.v_request_history
    group by provider
)
select provider, requests, tokens, round(spend, 8) as spend_usd,
       round(spend * 1000000 / nullif(tokens, 0), 4) as usd_per_million
from usage
order by spend desc, provider;
