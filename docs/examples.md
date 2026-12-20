# Explore a disposable demo

For automatic verification use the [one-command runner](../README.md).
For interactive work use a separate development server that you control.
Check the destination before proceeding. The examples assume a fresh database
and a role allowed to create databases and install btree_gist.

```bash
psql -X -d postgres -c '\conninfo'
createdb semester_demo && (
  set -e
  export PGDATABASE=semester_demo
  psql -X -v ON_ERROR_STOP=1 -1 -f schema.sql -f seed.sql
  psql -X -v ON_ERROR_STOP=1 -f scripts/provider_costs.sql
  psql -X -v ON_ERROR_STOP=1 -f scripts/filter_catalog.sql
  psql -X -v ON_ERROR_STOP=1 -v account_id=1 -v amount=10 -f scripts/deposit.sql
  psql -X -v ON_ERROR_STOP=1 -v rid=example -v key=K1 -v offering=1 -v tin=2000 -v tout=1000 -f scripts/request.sql
  psql -X -v ON_ERROR_STOP=1 -f scripts/check_integrity.sql
)
```

The catalog filter returns three offerings of Lumen Chat. On offering 1 the
new tariff charges $0.30 per million input tokens and $0.80 per million
output tokens. The example costs (2,000 × 0.30 + 1,000 × 0.80) / 1,000,000
= **$0.0014**. Running the same request ID again should fail. All seven
checks should still report zero violations. This manual path leaves the
demo database in place for inspection.

Connect with `psql -X -d semester_demo` to compare historical and current charges.

```sql
select request_id, tariff_id, input_price_snapshot, output_price_snapshot, cost
from v_request_history
where offering_id = 1
order by request_id;
```
