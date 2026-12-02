# Promotion record

Each release (`vX.Y.Z`, pinned as `baseRevision`) records what it was promoted from:
a `- Testbed:`, a `- Components:` (images, charts, usage reporter, OPA policy
bundle, Rucio fork commit) and an `- Evidence:` line (E2E run links) under its
heading. The Release workflow checks all three lines and publishes them as the
release notes.

## Unreleased

## v0.3.0
- Testbed: dep-dlm-testbed `v0.3.0` (`make sync`)
- Components: dep-dlm-containers v0.2.0, dep-dlm-helm-charts v0.2.1, dep-dlm-usage-reporter v0.4.1, rucio-opa-policy-package v0.2.2, RI-SCALE/rucio-helm-charts `e69bb891a7045d64ec0fb72198ce7e502fed83a3`
- Evidence: [on-premise E2E, ls-aai-dev/managed](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/46863249166) · [ls-aai-dev/unmanaged](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/46868813595) · [egi-dev/unmanaged](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/46872039239)

## v0.2.0
- Testbed: dep-dlm-testbed `v0.2.0` (`make sync`)
- Components: dep-dlm-containers v0.1.0, dep-dlm-helm-charts v0.1.0, dep-dlm-usage-reporter v0.4.1
- Evidence: [on-premise E2E, ls-aai-dev/managed](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/46430374501) · [ls-aai-dev/unmanaged](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/46427118236) · [egi-dev/unmanaged](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/46419557811)

## v0.1.0
- Testbed: dep-dlm-testbed `a5af379b7c47d353e7b1ff30700ad26c7b5105c1` (`make sync`)
- Evidence: [on-premise E2E, ls-aai-dev/managed](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/44286400053) · [ls-aai-dev/unmanaged](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/44280835550) · [egi-dev/unmanaged](https://github.com/RI-SCALE/dep-dlm-deployment/actions/runs/44261580715)
