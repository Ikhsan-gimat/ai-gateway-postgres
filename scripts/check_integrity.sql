-- Диагностика редакции 3.0. Отчёт выявляет расхождения в текущем снимке БД.
-- Для каждого вида проверки выводятся количество и ID проблемных строк.
begin isolation level repeatable read read only;

with
deposit_totals as (
    select d.account_id, sum(d.amount) as total
    from public.deposits d
    group by d.account_id
),
charge_totals as (
    select k.user_id, sum(r.cost) as total
    from public.requests r
    join public.api_keys k on k.id = r.api_key_id
    group by k.user_id
),
account_balances as (
    select a.id, a.balance, coalesce(d.total, 0) - coalesce(c.total, 0) as expected_balance
    from public.accounts a
    left join deposit_totals d on d.account_id = a.id
    left join charge_totals c on c.user_id = a.user_id
),
tariff_chain as (
    select t.id, t.valid_to,
        lead(t.id) over by_version as next_id,
        lead(t.valid_from) over by_version as next_start
    from public.tariffs t
    window by_version as (partition by t.offering_id order by t.valid_from, t.id)
),
checks (no, check_name) as (
    values
        (1, 'users_without_accounts'),
        (2, 'balance_mismatch'),
        (5, 'price_snapshot_mismatch'),
        (6, 'request_cost_mismatch'),
        (7, 'request_outside_tariff'),
        (9, 'tariff_audit_mismatch'),
        (10, 'tariff_chain_mismatch')
),
issues (no, entity_id, detail) as (
    select 1, u.id, null::jsonb
    from public.users u
    where not exists (select from public.accounts a where a.user_id = u.id)

    union all
    select 2, b.id, jsonb_build_object('stored_balance', b.balance, 'expected_balance', b.expected_balance)
    from account_balances b
    where b.balance is distinct from b.expected_balance

    union all
    select 5, r.id, jsonb_build_object('tariff_id', t.id)
    from public.requests r
    join public.tariffs t on t.id = r.tariff_id
    where (r.input_price_snapshot, r.output_price_snapshot)
          is distinct from (t.input_price, t.output_price)

    union all
    select 6, r.id, null
    from public.requests r
    where r.cost is distinct from
        (r.input_tokens * r.input_price_snapshot + r.output_tokens * r.output_price_snapshot) * 0.000001

    union all
    select 7, r.id, jsonb_build_object('tariff_id', t.id)
    from public.requests r
    join public.tariffs t on t.id = r.tariff_id
    where r.created_at < t.valid_from or r.created_at >= t.valid_to

    union all
    select 9, a.id, jsonb_build_object('old_tariff_id', prev.id, 'new_tariff_id', nxt.id)
    from public.tariff_audit a
    join public.tariffs prev on prev.id = a.old_tariff_id
    join public.tariffs nxt on nxt.id = a.new_tariff_id
    -- Текущее состояние актора не доказывает его состояние в момент смены.
    where prev.offering_id <> nxt.offering_id
       or prev.valid_to is distinct from nxt.valid_from
       or prev.valid_from >= nxt.valid_from
       or a.changed_at > nxt.valid_from

    union all
    select 10, t.id, jsonb_build_object('expected_next_tariff_id', t.next_id)
    from tariff_chain t
    where t.valid_to is distinct from t.next_start
       or (t.next_id is not null and not exists (
           select from public.tariff_audit a where a.old_tariff_id = t.id and a.new_tariff_id = t.next_id
       ))
)
select c.check_name, count(i.entity_id) as violations,
    coalesce(
        jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id', i.entity_id, 'detail', i.detail))
                  order by i.entity_id) filter (where i.entity_id is not null),
        '[]'::jsonb
    ) as affected
from checks c
left join issues i on i.no = c.no
group by c.no, c.check_name
order by c.no;

rollback;
