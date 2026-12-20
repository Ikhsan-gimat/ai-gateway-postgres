# Data model and transaction boundaries

The authoritative DDL is [schema.sql](../schema.sql). The diagram shows
the main foreign keys. A registered user receives an account in the same
transaction. The unique foreign key prevents multiple accounts, while a
reconciliation check detects missing ones.

```mermaid
erDiagram
    USERS ||--o| ACCOUNTS : owns
    USERS ||--o{ API_KEYS : creates
    ACCOUNTS ||--o{ DEPOSITS : receives
    API_KEYS ||--o{ REQUESTS : identifies
    TARIFFS ||--o{ REQUESTS : prices
    MODEL_OFFERINGS ||--o{ TARIFFS : versions
    PROVIDERS ||--o{ MODEL_OFFERINGS : serves
    MODELS ||--o{ MODEL_OFFERINGS : lists
    DEVELOPERS ||--o{ MODELS : develops
    MODELS ||--o{ MODEL_CAPABILITIES : supports
    CAPABILITIES ||--o{ MODEL_CAPABILITIES : defines
    MODELS ||--o{ MODEL_CATEGORY_LINKS : has
    MODEL_CATEGORIES ||--o{ MODEL_CATEGORY_LINKS : classifies
    USERS ||--o{ TARIFF_AUDIT : changes
    TARIFFS ||--o{ TARIFF_AUDIT : previous
    TARIFFS ||--o{ TARIFF_AUDIT : replacement
```

## Why keep both the tariff and its prices?

One model can be served by several providers. A tariff belongs to that
specific offering. A GiST exclusion constraint prevents overlapping periods
for the same offering. The interval includes its start and excludes its end.
The change_tariff function locks the offering, closes the old period, adds
the new row and records the change. The historical snapshot allows a direct
comparison against the referenced version during reconciliation.

## Concurrent charges

At read committed isolation the request script locks the relevant catalog
rows and tariff for shared reading, then the account for update. The trigger
checks the snapshot and cost again, including for direct inserts. A guarded
update debits the account only if the balance covers the charge. Raising
an exception reverses the insert. An existing request identifier cannot
produce a second successful charge. A duplicate normally raises a uniqueness
error, so callers must distinguish a replay from a new request.

## Read models

| View | Grain |
|---|---|
| v_user_usage | One row per user, including users without requests |
| v_request_history | One priced request with model and provider |
| v_financial_history | One deposit or positive charge, with signed amount |
| v_available_offerings | Active offering and price at statement time |
| v_safe_api_keys | Active key metadata without the key identifier |

Reconciliation covers missing accounts, balance differences, price snapshots,
recomputed charges, timestamps outside tariff periods, audit links and gaps
in the tariff chain. A clean report describes the current dataset only.
