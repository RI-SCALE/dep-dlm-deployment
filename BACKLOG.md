# Backlog

## Alerting

Prometheus on the node evaluates the chart's alert rules, but nothing is
notified. Add Alertmanager with the RI's channel (mail, Mattermost, ...) once
one exists; on GKE the alert policies live in Cloud Monitoring (Terraform).

Done when a firing test alert reaches the channel.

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
(snapshots, unseal keys); GKE relies on Cloud SQL backups. Prometheus and
Loki data on the node are not backed up.

Done when a restore is documented and tested once.
