# dep-dlm-deployment

GitOps deployment of the DEP DLM data orchestration layer (Rucio server and
daemons, FTS, OPA, usage reporter) for RI-SCALE partners. Each RI runs its own
instance, with its own cluster, secrets store and upgrade pace.

Developed within RI-SCALE WP2 (DEP data lifecycle management).

Patterns are validated in
[dep-dlm-testbed](https://github.com/RI-SCALE/dep-dlm-testbed) first and then
promoted here (see `PROMOTION.md`).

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
| `docs/` | [Single-node install, configuration, upgrades](docs/single-node.md); deployment diagrams (`make diagrams`) |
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
  - `dep-dlm-config` keys: `server.cfg`, `alembic.ini`, `idpsecrets.json`,
    `fts3config`, `fts3restconfig`, `docker-entrypoint.sh`; with observability,
    `rucio-db-dsn`, `fts-db-dsn`; with the usage reporter,
    `usage-reporter-{token-url,client-id,scope,resource,client-secret}`.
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

## Order of a sync

```mermaid
flowchart LR
  w3["wave -3<br/>ClusterSecretStore"] --> w2["wave -2<br/>ExternalSecrets<br/>dep-dlm-certs, dep-dlm-config<br/>+ ConfigMaps"]
  w2 --> w1["wave -1 (Sync hook)<br/>rucio-bootstrap-db Job"]
  w1 --> w0["wave 0<br/>rucio-server, rucio-daemons,<br/>FTS, OPA, usage reporter,<br/>observability"]
  w0 --> post["PostSync hook<br/>opa-init Job<br/>(authz.rego + ODRL data)"]
```

| Wave | Resources |
|---|---|
| -3 | `ClusterSecretStore` |
| -2 | ExternalSecrets `dep-dlm-certs`, `dep-dlm-config`; ConfigMaps |
| -1 | `rucio-bootstrap-db` Job (Sync hook) |
| 0 | rucio-server, rucio-daemons, FTS, OPA, usage reporter (CronJob), observability |
| PostSync | `opa-init` Job (pushes authz.rego and ODRL data) |

## Getting started

```bash
git clone https://github.com/RI-SCALE/dep-dlm-deployment.git
make lint                                                    # renders every environment from the vendored subcharts
make bootstrap ENV=reference/staging ARGS=--install-argocd   # from that cluster's kubectl context
```

On GKE, get that context with
`gcloud container clusters get-credentials <cluster> --zone <zone> --project <project>`.

## First sync

The dep-dlm Application might fail its first attempts until External Secrets
(CRDs and webhook) is up, typically with `no endpoints available for service
"<eso>-webhook"`. This is expected: the sync retries with backoff (30 s up to
5 min) and converges in a few minutes. Watch it with:

```bash
kubectl -n argocd get applications -w
kubectl -n <namespace> get externalsecret,jobs,pods,gateway,httproute
# e.g.
kubectl -n dep-dlm-staging get externalsecret,jobs,pods,gateway,httproute
```

If ESO is Healthy but the Application is still waiting in backoff, force a
refresh instead of waiting:

```bash
kubectl -n argocd annotate application dep-dlm-<ri>-<stage> \
  argocd.argoproj.io/refresh=hard --overwrite
# e.g.
kubectl -n argocd annotate application dep-dlm-reference-staging argocd.argoproj.io/refresh=hard --overwrite
```

`kubectl -n argocd get application dep-dlm-<ri>-<stage> -o yaml` shows the
last sync result under `status.operationState` if it does not converge.

## Argo CD UI

```bash
make argocd-open   # port-forwards argocd-server to https://localhost:8080 until Ctrl-C
```

It prints the initial `admin` password (from `argocd-initial-admin-secret`).
The certificate is self-signed, so accept the browser warning. In the
devcontainer, VS Code forwards port 8080 to the host.

![Argo CD UI: dep-dlm-reference-staging Synced and Healthy](./images/argocd-web-ui.png)

## Releasing

A promotion copies the deployed files from a validated testbed tag; chart
versions in `Chart.yaml` and image tags in `values.yaml` are set to the
releases that tag was tested with. The reference environments
(`reference/staging`, `reference-onprem/staging`) always track `main`, so
the E2E validates main before it is tagged; RI environments pin
`baseRevision` to a release tag. A release needs the on-premise E2E; the GKE
reference workflow is optional, run when a partner plans to deploy on GCP.

```mermaid
flowchart LR
  a["Testbed tag<br/>passes CI + staging"] --> b["PR: make sync, make deps<br/>merge to main"]
  b --> c["On-premise E2E<br/>on main"]
  c --> d["PROMOTION.md<br/>(testbed, components, run links);<br/>tag vX.Y.Z"]
  d --> r["Release workflow:<br/>checks PROMOTION.md,<br/>publishes GitHub Release"]
  r --> e["RI environments bump<br/>baseRevision to the tag"]
```

```bash
make sync TESTBED=<testbed tag>        # files/ from the testbed
# set the chart versions in Chart.yaml and the image tags to the testbed's
make deps && make lint                 # re-vendor the subcharts (needs helm-git for Rucio)
# open a PR, review the diff, merge to main
# run the on-premise E2E workflow on main for each scope profile / token mode,
# with testbed_ref=<testbed tag>; don't merge anything else meanwhile
# PROMOTION.md: add testbed, components and run links; rename "## Unreleased"
# to "## vX.Y.Z" and add a new empty "## Unreleased"; commit on main
git tag -a vX.Y.Z -m "dep-dlm vX.Y.Z" && git push origin vX.Y.Z   # Release workflow checks and publishes
# RI environments: bump baseRevision to vX.Y.Z in a PR
```

Rolling back: set an RI environment's `baseRevision` back to the previous tag
and restore the databases if the release migrated a schema
([docs/single-node.md](docs/single-node.md#3-upgrades-patching-and-rollback)).

`TESTBED` also takes a sha, a branch or a local checkout. The Rucio fork
(`RI-SCALE/rucio-helm-charts`) is pinned by commit, the OCI charts by version.
Only `make deps` needs network access (and helm-git); Argo CD renders the
committed `.tgz` subcharts. Run it only when a version or ref changes, since
Helm rewrites the archives with new timestamps.

## Adding an environment

0. On premise, prepare the machine first: [docs/single-node.md](docs/single-node.md).
1. Copy `environments/reference/staging/` (cloud, Secret Manager) or
   `environments/reference-onprem/staging/` (on premise, Vault) to
   `environments/<ri>/<stage>/`.
2. Set namespace, ESO, secrets store, remote secret keys, DB host and, on GKE,
   the Gateway.
3. Seed the store with the keys listed under [Requirements](#requirements).
4. `make bootstrap ENV=<ri>/<stage> ARGS=--install-argocd` on that cluster.
