# Backlog

## Observability on premise

Enable the `observability` chart on `reference-onprem/staging`, as on GKE.

- Seed `rucio-db-dsn` and `fts-db-dsn` in Vault
- Metrics storage on the node (local PV) with retention
- Grafana via Traefik or port-forward; document in `docs/single-node.md`

Done when the on-premise E2E is green with observability enabled.

## TLS and certificate renewal

The Gateway is HTTP only. Add HTTPS with automated issuance and renewal:
cert-manager (ACME or internal issuer), the RI's PKI (e.g. Vault PKI) or GKE
managed certificates.

- Decide whether the `dep-dlm-certs` host certificates are renewed the same way
- Decide whether to route FTS (REST, web monitoring) through the Gateway on
  premise; today it is in-cluster only
- Follow the testbed's runbook 08

Done when both reference environments serve Rucio over HTTPS with renewal
needing no manual steps.

## Backups on premise

Back up the host PostgreSQL (Rucio catalogue), MySQL (FTS) and Vault
(snapshots, unseal keys); GKE relies on Cloud SQL backups.

Done when a restore is documented and tested once.
