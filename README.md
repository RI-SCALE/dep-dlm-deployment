# dep-dlm-deployment

GitOps deployment of the DEP DLM data orchestration layer (Rucio server and
daemons, FTS, OPA, usage reporter) for RI-SCALE partners. Each RI runs its own
instance, with its own cluster, secrets store and upgrade pace.

Developed within RI-SCALE WP2 (DEP data lifecycle management).

Patterns are validated in
[dep-dlm-testbed](https://github.com/RI-SCALE/dep-dlm-testbed) first and then
promoted here (see [docs/releasing.md](docs/releasing.md) and `PROMOTION.md`).

```mermaid
flowchart LR
  subgraph repo["dep-dlm-deployment (git)"]
    direction TB
    chart["charts/dep-dlm<br/>umbrella chart<br/>files/ + vendored subcharts"]
    envs["environments/&lt;ri&gt;/&lt;stage&gt;/<br/>env.yaml + values.yaml"]
  end
  testbed["dep-dlm-testbed<br/>(validated commit)"] -- "make sync: files/" --> chart
  charts["dep-dlm-helm-charts,<br/>dep-dlm-usage-reporter<br/>(OCI releases)"] -- "make deps: fts, opa,<br/>observability, usage-reporter<br/>@ version" --> chart
  fork["RI-SCALE/rucio-helm-charts<br/>(fork)"] -- "make deps:<br/>rucio-server/-daemons @ sha" --> chart
  images["dep-dlm-containers<br/>(image release)"] -- "image tags<br/>in values.yaml" --> chart

  subgraph cluster["one cluster per RI"]
    direction TB
    argo["Argo CD<br/>ApplicationSet"]
    eso["External Secrets"]
    ns["namespace<br/>Rucio server + daemons,<br/>FTS, OPA, usage reporter,<br/>observability"]
    argo --> eso
    argo --> ns
    eso -- "dep-dlm-certs,<br/>dep-dlm-config" --> ns
  end

  chart --> argo
  envs --> argo
  store[("Secret store<br/>GCP Secret Manager | Vault")] --> eso
  db[("PostgreSQL (Rucio)<br/>MySQL (FTS)")] --- ns
```

## Layout

| Path | What |
|---|---|
| `charts/dep-dlm/` | Thin umbrella over the dep-dlm-helm-charts and dep-dlm-usage-reporter (OCI, released versions) and the Rucio fork charts (`RI-SCALE/rucio-helm-charts`, `git+https`, pinned to a commit until upstream), all vendored as `.tgz` in `charts/`, plus secrets, ConfigMaps, DB bootstrap, optional Gateway; images from dep-dlm-containers releases |
| `charts/dep-dlm/files/` | Patches, scripts and OPA policies copied from the testbed by `make sync`, in the testbed's layout |
| `environments/<ri>/<stage>/` | `env.yaml` (namespace, pinned `baseRevision`, ESO) and `values.yaml` (overrides only) |
| `argocd/` | `root.yaml.tmpl` (External Secrets + ApplicationSet per environment), `traefik.yaml.tmpl` (on premise) |
| `terraform/` | Reference infrastructure: `environments/onprem` (GCE VM with kubeadm, host databases and Vault) and `environments/gke` (GKE, Cloud SQL, Secret Manager, from the testbed's modules) |
| `mk/` | Make includes: `config.mk` (IdP profiles, E2E), `terraform.mk`, `onprem.mk`, `gke.mk` |
| `.github/workflows/` | Reference E2E, on-premise and GKE (terraform, gitops, e2e, destroy); static checks; release on `v*` tags |
| `scripts/` | `bootstrap.sh`, `sync-from-testbed.sh` |
| `docs/` | [Single-node install](docs/single-node.md), [operations](docs/operations.md) (sync order, first sync, troubleshooting), [releasing](docs/releasing.md); ADRs; deployment diagrams (`make diagrams`) |
| `.devcontainer/` | kubectl, Helm with helm-git, yq, gcloud, Terraform, graphviz |

`<ri>` is `eiscat`, `enes`, `euro-bioimaging`, `bbmri`, `reference` or
`reference-onprem`; `<stage>` is `staging` or `production`. Environments are
added when there is something real to deploy. `reference/staging` runs on its
own GKE cluster in the testbed's staging project (`terraform/environments/gke`),
`reference-onprem/staging` on one GCE VM (`terraform/environments/onprem`).

## Secrets stores

| `secretStore.provider` | Use |
|---|---|
| `gcpsm` | GCP Secret Manager, Workload Identity (public cloud) |
| `vault` | Vault, Kubernetes auth (on premise) |

## Reference deployments

The two validated setups (click for full size). Regenerate them with `make diagrams`.

<table>
<tr>
<th>reference/staging: GKE, <code>gcpsm</code></th>
<th>reference-onprem/staging: kubeadm VM, <code>vault</code></th>
</tr>
<tr>
<td valign="top"><a href="docs/diagrams/generated/reference_staging_gcp.png"><img src="docs/diagrams/generated/reference_staging_gcp.png" width="900"></a></td>
<td valign="top"><a href="docs/diagrams/generated/reference_onprem_staging.png"><img src="docs/diagrams/generated/reference_onprem_staging.png" width="900"></a></td>
</tr>
</table>

## Requirements

- A Kubernetes cluster (Argo CD is installed by `make bootstrap ... ARGS=--install-argocd`,
  External Secrets by the root Application); for routing, a Gateway API implementation.
- A secrets store, GCP Secret Manager or Vault (see [Secrets stores](#secrets-stores)),
  seeded with:
  - `dep-dlm-config` keys: `server.cfg` (its `[database] default` must reach the
    Rucio database from the cluster; the DB bootstrap job uses it too),
    `alembic.ini`, `idpsecrets.json`, `fts3config`, `fts3restconfig`,
    `docker-entrypoint.sh`; with observability, `rucio-db-dsn`, `fts-db-dsn`;
    with the usage reporter, `usage-reporter-{token-url,client-id,scope,resource,client-secret}`.
  - `dep-dlm-certs` keys: `hostcert.pem`, `hostkey.pem`, `hostcert_with_key.pem`,
    `rucio_ca.pem`, `tls_ca_bundle.pem`, `5fca1cb1.0`, `5fca1cb1.signing_policy`.
- External PostgreSQL (Rucio) and MySQL (FTS); an OIDC IdP profile as in the
  [testbed's runbook 05](https://github.com/RI-SCALE/dep-dlm-testbed/blob/main/docs/runbooks/05-adding-a-new-idp-profile.md).

For one machine (kubeadm with PostgreSQL, MySQL and Vault on the host), see [docs/single-node.md](docs/single-node.md); it also explains each key.

## Known limitations

- Upstream Rucio and FTS are patched (testbed `patches/`); see the testbed's
  `docs/patches.md`.
- The Gateway is HTTP only (GKE Gateway; Traefik on premise); public TLS follows
  the testbed's runbook 08.
- Only Rucio is routed through the Gateway; FTS is reached in-cluster.
- OPA's policy is loaded by the `opa-init` PostSync hook: after an OPA restart
  without a sync, Rucio denies requests until the next sync or `make opa-ingest ENV=<ri>/<stage>`.

## Getting started

```bash
git clone https://github.com/RI-SCALE/dep-dlm-deployment.git
make lint                                                    # renders every environment from the vendored subcharts
make bootstrap ENV=reference/staging ARGS=--install-argocd   # from that cluster's kubectl context
```

On GKE, get that context with
`gcloud container clusters get-credentials <cluster> --zone <zone> --project <project>`.
The first sync takes a few minutes; [docs/operations.md](docs/operations.md)
explains the sync order, what to expect, the Argo CD UI and how to unstick a sync.

## Adding an environment

0. On premise, prepare the machine first: [docs/single-node.md](docs/single-node.md).
1. Copy `environments/reference/staging/` (cloud, Secret Manager) or
   `environments/reference-onprem/staging/` (on premise, Vault) to
   `environments/<ri>/<stage>/`.
2. Set namespace, ESO, secrets store, remote secret keys and, on GKE,
   the Gateway.
3. Seed the store with the keys listed under [Requirements](#requirements).
4. `make bootstrap ENV=<ri>/<stage> ARGS=--install-argocd` on that cluster.

## Provisioning your own infrastructure

Any Kubernetes cluster with PostgreSQL, MySQL and a secrets store works (see
[Requirements](#requirements)). If you want to provision on GCP, the Terraform
roots (`terraform/environments/gke`, `terraform/environments/onprem`) are
optional templates: they need a project with the APIs they use enabled, a
state bucket and credentials allowed to create the resources; each root
creates its own VPC. Run them with your own `terraform.tfvars`, then
`make bootstrap` as in step 4. Keep your environment in
`environments/<ri>/<stage>/` or in your own values repository
([ADR-001](docs/adrs/adr-001-partner-ownership-of-environments.md)). The
reference workflows in this repository only validate `main` for DEP DLM.

## Releasing

The reference environments track `main`; RI environments pin `baseRevision`
to a release tag. A release copies the files of a validated testbed tag, needs
the on-premise E2E on `main` and is recorded in `PROMOTION.md`; see
[docs/releasing.md](docs/releasing.md).
