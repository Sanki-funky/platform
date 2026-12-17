#!/usr/bin/env bash
# Installs or upgrades the shared infrastructure. The chart versions are pinned
# here, and each release's values are in the folder of the same name next to
# this script: values.yaml, plus <target>.yaml if it exists.
#
#   deploy/infrastructure/install.sh dev              # namespace dev: NATS and the routes
#   deploy/infrastructure/install.sh prod --dry-run   # only render, change nothing
#   deploy/infrastructure/install.sh cluster          # cluster-wide: Kong, in namespace kong
#
# The infra workflow (.github/workflows/infra.yml) runs it for dev and prod.
# `cluster` needs cluster-admin rights (ClusterRoles, CRDs), which CI doesn't
# have on purpose: run it by hand from Cloud Shell. See README.md.
set -euo pipefail

NATS_CHART_VERSION=2.15.3   # https://github.com/nats-io/k8s/releases
KONG_CHART_VERSION=0.24.0   # kong/ingress: https://github.com/Kong/charts/releases

usage() { echo "usage: $0 dev|prod|cluster [--dry-run]" >&2; exit 2; }

target="${1:-}"
[[ "$target" == dev || "$target" == prod || "$target" == cluster ]] || usage
dry_run=false
case "${2:-}" in
  "") ;;
  --dry-run) dry_run=true ;;
  *) usage ;;
esac

here="$(cd "$(dirname "$0")" && pwd)"

# install RELEASE NAMESPACE CHART [helm args...]
# CHART is an upstream chart name (with --repo/--version in the args) or a local path.
install() {
  local release="$1" namespace="$2" chart="$3"
  shift 3
  local args=("$@" --namespace "$namespace" -f "$here/$release/values.yaml")
  if [[ -f "$here/$release/$target.yaml" ]]; then
    args+=(-f "$here/$release/$target.yaml")
  fi

  if $dry_run; then
    echo "--- $release ($target): render only"
    helm template "$release" "$chart" "${args[@]}" > /dev/null
    return
  fi

  echo "--- $release ($target, namespace $namespace)"
  helm upgrade --install "$release" "$chart" "${args[@]}" \
    --create-namespace --wait --timeout 10m
  # A chart's own smoke test, if it has one.
  helm test "$release" --namespace "$namespace" --logs
}

case "$target" in
  cluster)
    install kong kong ingress \
      --repo https://charts.konghq.com --version "$KONG_CHART_VERSION"
    ;;
  dev | prod)
    install nats "$target" nats \
      --repo https://nats-io.github.io/k8s/helm/charts/ --version "$NATS_CHART_VERSION"
    install routes "$target" "$here/routes"
    ;;
esac
