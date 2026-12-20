# AI Gateway · PostgreSQL billing and model catalog

**SemesterDB v3 · Academic project · PostgreSQL 18 · PL/pgSQL · Python 3.11**

What happens when two requests each cost $4 and the account holds $5?
This database serializes charges against the same account. In the concurrency
test, one request succeeds, the other rolls back and the balance ends at $1.

I built SemesterDB for a university database course to model a multi-provider
AI gateway inspired by OpenRouter. The scope is the database layer. It records
model usage and prices without calling an AI provider or moving real money.

[Design and ER diagram](docs/design.md) · [SQL examples](docs/examples.md) · [Русское описание](docs/ru.md)

## Reproduce the results

On macOS or Linux, use a **non-root** account with Python 3.11+ and the
PostgreSQL 18 server, client and contrib extension `btree_gist` installed.
Put `initdb`, `pg_ctl`, `createdb` and `psql` from the same installation on PATH.
For example, if pg_config points to PostgreSQL 18, run
`export PATH="$(pg_config --bindir):$PATH"` first.

```bash
python3 verify.py
```

No Python packages, credentials or running server are required.
[The runner](verify.py) creates a disposable cluster in a private directory,
disables TCP, uses four separate databases and stops the server on exit.
It ignores inherited PostgreSQL connection settings. The original SQL
assertions print some Russian messages. Look for this final line.

```text
PASS: all checks completed and temporary cluster removed.
```

Alternatively, with Docker running, build the test image from this directory.

```bash
docker build -t semesterdb-check .
docker run --rm --network none semesterdb-check
```

## From a request to a charge

```mermaid
flowchart LR
    A[Key and model offering] --> B[Lock and read active tariff]
    B --> C[Record token counts and price snapshot]
    C --> D{Billing trigger}
    D -->|Enough credit| E[Debit and commit]
    D -->|Rejected| F[Roll back request]
```

The [schema](schema.sql) defines 15 tables, 16 foreign keys and five views.
Tariffs use non-overlapping validity intervals. Each request stores its
input and output prices so a later price change cannot rewrite past costs.

| Question | Where to look |
|---|---|
| Which providers offer a model matching the filters? | [Catalog query](scripts/filter_catalog.sql) |
| How does a deposit update two tables atomically? | [Deposit transaction](scripts/deposit.sql) |
| Which locks prevent double spending? | [Request transaction](scripts/request.sql) and the billing trigger |
| Does the ledger agree with recorded balances? | [Seven reconciliation checks](scripts/check_integrity.sql) |
| Which provider accounts for the most spend? | [Provider analysis](scripts/provider_costs.sql) |

## Demo results

The [synthetic seed](seed.sql) creates 12 users, 20 requests, 22 tariff
versions and 11 currently available offerings. The analysis below uses
the seeded state before the extra example request.

| Provider | Requests | Tokens | Spend (USD) | USD per million tokens |
|---|---:|---:|---:|---:|
| Pine Server | 2 | 3,304 | 0.01034865 | 3.1322 |
| Wave Host | 2 | 3,118 | 0.00869360 | 2.7882 |
| Nova Inference | 2 | 2,210 | 0.00808000 | 3.6561 |

Pine Server has the highest total cost. Nova Inference has the highest
effective unit cost, but processed fewer tokens. These rates reflect the
observed input/output mix and historical tariffs. The fictional sample
cannot establish which real provider is cheapest.

## Verification and limits

- [Registration](tests/test_register_user.sql) checks normalization, invalid
  input, duplicates and rollback. [A two-session test](tests/test_register_user_concurrent.sql)
  verifies that competing registrations create one user and one account.
- [Billing tests](tests/test_v3.py) cover concurrent charges and deposits,
  duplicate request IDs, tariff changes, deactivated keys, immutable history
  and reporting. All seven reconciliation checks must return zero issues.
- This portfolio edition preserves the original v3 schema and transaction
  scripts. It adds anonymized fixtures, automated test orchestration, the
  provider report and English documentation. The original submission and
  private course materials are kept separately.

This is a teaching model. Key labels such as K1 are synthetic identifiers.
Use only disposable databases. Before production use, design role-based
database permissions, trusted caller authentication and an operational
backup process. See [security boundaries](SECURITY.md).
