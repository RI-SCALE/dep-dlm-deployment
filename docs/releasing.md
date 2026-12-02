# Releasing

A promotion copies the deployed files from a validated testbed tag; chart
versions in `Chart.yaml`, image tags and the OPA policy bundle version
(`opa.policyBundle.version`) in `values.yaml` are set to the releases that
tag was tested with. The reference environments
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
make sync TESTBED=<testbed tag>        # files/ from the testbed; update ALLOW in sync-from-testbed.sh if the testbed's layout changed
# set the chart versions in Chart.yaml, the image tags and opa.policyBundle.version to the testbed's
make deps && make lint                 # re-vendor the subcharts (needs helm-git for Rucio)
# open a PR, review the diff, merge to main
# run the on-premise E2E workflow on main for each scope profile / token mode,
# with testbed_ref=<testbed tag>; don't merge anything else meanwhile
# PROMOTION.md: add testbed (tag), components (incl. policy bundle and Rucio fork commit)
# and run links; rename "## Unreleased" to "## vX.Y.Z" and add a new empty "## Unreleased"; commit to main
git tag -a vX.Y.Z -m "dep-dlm vX.Y.Z" && git push origin vX.Y.Z   # Release workflow checks and publishes
# RI environments: bump baseRevision to vX.Y.Z in a PR
```

Rolling back: set an RI environment's `baseRevision` back to the previous tag
and restore the databases if the release migrated a schema
([single-node.md](single-node.md#3-upgrades-patching-and-rollback)).

`TESTBED` also takes a sha, a branch or a local checkout. The Rucio fork
(`RI-SCALE/rucio-helm-charts`) is pinned by commit, the OCI charts by version.
Only `make deps` needs network access (and helm-git); Argo CD renders the
committed `.tgz` subcharts. Run it only when a version or ref changes, since
Helm rewrites the archives with new timestamps.

The umbrella chart isn't packaged or pushed: Argo CD renders it from git at
`baseRevision`, so the release tag is its version and `version` in
`Chart.yaml` stays fixed.
