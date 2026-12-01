# Operations

How a sync runs, what the first one looks like, and how to unstick it.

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
| -1 | `rucio-bootstrap-db` Job (Sync hook; waits for the database in `server.cfg`'s `[database] default`) |
| 0 | rucio-server, rucio-daemons, FTS, OPA, usage reporter (CronJob), observability |
| PostSync | `opa-init` Job (pushes authz.rego and ODRL data) |

## First sync

The dep-dlm Application might fail its first attempts until External Secrets
(CRDs and webhook) is up, typically with `no endpoints available for service
"<eso>-webhook"`. This is expected: the sync retries with backoff (30 s up to
5 min) and converges in a few minutes. Watch it with:

```bash
kubectl -n argocd get applications -w
kubectl -n <namespace> get externalsecret,jobs,pods,gateway,httproute
```

On GKE, the Gateway reports `Programmed` a few minutes before its load
balancer serves traffic; until then requests get Google's 404.

## Troubleshooting

**Waiting in backoff although ESO is Healthy**: force a refresh:

```bash
kubectl -n argocd annotate application dep-dlm-<ri>-<stage> \
  argocd.argoproj.io/refresh=hard --overwrite
```

**A fix is on the branch, but resources keep the old values**: the
Application is retrying an operation started from an older commit (a retry
keeps its revision). Replace it with a sync of the branch:

```bash
APP=dep-dlm-<ri>-<stage>
kubectl -n argocd patch application $APP --type json -p '[{"op":"remove","path":"/operation"}]'
kubectl -n argocd annotate application $APP argocd.argoproj.io/refresh=hard --overwrite
kubectl -n argocd patch application $APP --type merge \
  -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{"revision":"main"}}}'
```

The reference workflows do this when the last sync is not on the commit under
test.

**Anything else**: `kubectl -n argocd get application dep-dlm-<ri>-<stage> -o yaml`
shows the last sync result under `status.operationState`.

## Argo CD UI

```bash
make argocd-open   # port-forwards argocd-server to https://localhost:8080 until Ctrl-C
```

It prints the initial `admin` password (from `argocd-initial-admin-secret`).
The certificate is self-signed, so accept the browser warning. In the
devcontainer, VS Code forwards port 8080 to the host.

![Argo CD UI: dep-dlm-reference-staging Synced and Healthy](../images/argocd-web-ui.png)
