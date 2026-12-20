# Security boundaries

Run the examples on synthetic data in a disposable environment. The verifier
uses a new local cluster, a private socket directory and no TCP listener.
Local trust authentication applies only inside this temporary environment.
Do not reuse this configuration for a shared service.

The application-level admin identifier passed to change_tariff is not an
authenticated database principal. A privileged client could bypass normal
deposit and account instructions. The views do not grant or revoke access.
For a real service, separate owner, writer and reporting roles, constrain
direct writes and map authenticated identities to business permissions.

No real provider key is needed. Keep dumps, connection files, exports,
logs and university documents outside Git. Review staged files and history
before sharing. Report concerns privately to the maintainer without including
live credentials, personal records or production dumps.
