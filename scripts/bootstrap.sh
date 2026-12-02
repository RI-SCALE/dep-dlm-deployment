#!/usr/bin/env bash
# Bootstrap one environment on the current kubectl context.
#
#   scripts/bootstrap.sh reference/staging [--repo-url URL] [--install-argocd]
#
# Renders argocd/root.yaml.tmpl from environments/<ri>/<stage>/env.yaml and
# applies it. Argo CD then installs External Secrets and the dep-dlm release;
# ordering inside the release is handled by sync waves and hooks.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_PATH="${1:?usage: bootstrap.sh <ri>/<stage> [--repo-url URL] [--install-argocd]}"; shift
REPO_URL="${REPO_URL:-https://github.com/RI-SCALE/dep-dlm-deployment.git}"
ARGOCD_VERSION="${ARGOCD_VERSION:-v3.6.1}"   # tested on Kubernetes 1.34–1.37
INSTALL_ARGOCD=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo-url)       REPO_URL="$2"; shift 2 ;;
    --install-argocd) INSTALL_ARGOCD=1; shift ;;
    *) echo "Unknown arg: $1" >&2; exit 2 ;;
  esac
done

ENV_FILE="${REPO_ROOT}/environments/${ENV_PATH}/env.yaml"
[[ -f "$ENV_FILE" ]] || { echo "No such environment: $ENV_FILE" >&2; exit 1; }
for cmd in kubectl yq envsubst; do
  command -v "$cmd" >/dev/null || { echo "$cmd not found" >&2; exit 1; }
done

echo "==> Target cluster: $(kubectl config current-context)"
if [[ -t 0 && -z "${CI:-}" ]]; then
  read -r -p "Bootstrap ${ENV_PATH} here? [y/N] " ok
  [[ "$ok" == [yY] ]] || exit 1
fi

if [[ "$INSTALL_ARGOCD" -eq 1 ]]; then
  echo "==> Installing Argo CD ${ARGOCD_VERSION}"
  kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
  kubectl apply --server-side --force-conflicts -n argocd \
    -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
  kubectl -n argocd rollout status deploy/argocd-repo-server --timeout=300s
fi

export ENV_PATH REPO_URL
ENV_REVISION="$(yq '.envRevision' "$ENV_FILE")"
ESO_NAME="$(yq '.eso.name' "$ENV_FILE")"
ESO_NAMESPACE="$(yq '.eso.namespace' "$ENV_FILE")"
ESO_GCP_SA="$(yq '.eso.gcpServiceAccount // ""' "$ENV_FILE")"
export ENV_REVISION ESO_NAME ESO_NAMESPACE ESO_GCP_SA

echo "==> Applying root for ${ENV_PATH}"
# shellcheck disable=SC2016
envsubst '${ENV_PATH} ${REPO_URL} ${ENV_REVISION} ${ESO_NAME} ${ESO_NAMESPACE} ${ESO_GCP_SA}' \
  < "${REPO_ROOT}/argocd/root.yaml.tmpl" | kubectl apply -f -

TRAEFIK_CHART_VERSION="${TRAEFIK_CHART_VERSION:-42.4.0}"
if [[ "$(yq '.gateway.controller // ""' "$ENV_FILE")" == "traefik" ]]; then
  echo "==> Applying Traefik (Gateway API controller)"
  export TRAEFIK_CHART_VERSION
  # shellcheck disable=SC2016  # literal variable list for envsubst
  envsubst '${TRAEFIK_CHART_VERSION}' < "${REPO_ROOT}/argocd/traefik.yaml.tmpl" | kubectl apply -f -
fi

if [[ "$(yq '.observability.collector // ""' "$ENV_FILE")" == "alloy" ]]; then
  ALLOY_CHART_VERSION="${ALLOY_CHART_VERSION:-0.10.1}"   # as in the testbed
  DEP_DLM_NAMESPACE="$(yq '.namespace' "$ENV_FILE")"
  REMOTE_WRITE_URL="$(yq '.observability.remoteWriteUrl' "$ENV_FILE")"
  LOKI_PUSH_URL="$(yq '.observability.lokiPushUrl' "$ENV_FILE")"
  ENV_NAME="$ENV_PATH"
  export ALLOY_CHART_VERSION DEP_DLM_NAMESPACE REMOTE_WRITE_URL LOKI_PUSH_URL ENV_NAME
  # shellcheck disable=SC2016  # literal variable names for envsubst
  envsubst '${ALLOY_CHART_VERSION} ${DEP_DLM_NAMESPACE} ${REMOTE_WRITE_URL} ${LOKI_PUSH_URL} ${ENV_NAME}' \
    < "${REPO_ROOT}/argocd/alloy.yaml.tmpl" | kubectl apply -f -
fi

echo "==> Done. Watch: kubectl -n argocd get applications -w"
