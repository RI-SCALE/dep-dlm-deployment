---
status: accepted
date: 2026-11-30
decision-makers: DEP DLM (WP2)
informed: WP2
---

# ADR-002: Reference infrastructure from the testbed's Terraform modules

## Context and Problem Statement

The testbed provisions and validates the GKE staging infrastructure with its
own Terraform modules. In this repo, `reference/staging` has so far deployed
onto that cluster without its own CI, while the on-premise reference has its
own Terraform environment and workflow. Should the modules move to a shared
repository, or how else do both reference environments get validated here?

## Decision Outcome

No shared modules repository. Each reference environment here has its own
Terraform environment (`terraform/environments/<name>/`) built from the
testbed's modules, referenced as git sources pinned to a testbed commit,
and one workflow with the same structure (terraform, gitops, e2e, destroy).
`reference/staging` gets its own state prefix and cluster, independent of the
testbed's staging.

Infrastructure is then promoted like everything else: by bumping the testbed
tag. For partners these Terraform environments are optional templates (most
will bring their own infrastructure, see ADR-001); those who use them run
them with their own project, state and credentials (README, "Provisioning
your own infrastructure"). Revisit a shared modules repository, or moving the
modules here, when an RI provisions its own infrastructure from these modules.

### Consequences

* Good: both reference environments are provisioned and validated by this
  repo's CI, with one workflow structure; no new repository.
* Good: module versions follow the testbed tags already used for `make sync`.
* Bad: the testbed's module inputs and outputs become an interface; changes
  must appear in its release notes, and outputs the testbed's tooling reads
  (e.g. `rucio_database_private_ip` for its E2E) must stay.
* Bad: a second GKE cluster while a run is active; destroy it afterwards.
