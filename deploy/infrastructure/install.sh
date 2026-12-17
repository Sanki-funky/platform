#!/usr/bin/env bash
# Installs or upgrades the shared infrastructure (upstream Helm charts) in one
# namespace. The chart versions are pinned here, and the values are in the
# folder of the same name next to this script.
#
#   deploy/infrastructure/install.sh dev              # install into namespace dev
#   deploy/infrastructure/install.sh prod --dry-run   # only render, change nothing
#
# The infra workflow (.github/workflows/infra.yml) runs it. It works the same by
# hand, from any shell where kubectl points at the cluster (Cloud Shell, for example).
set -euo pipefail

NATS_CHART_VERSION=2.15.3   # https://github.com/nats-io/k8s/releases

usage() { echo "usage: $0 dev|prod [--dry-run]" >&2; exit 2; }

env="${1:-}"
[[ "$env" == dev || "$env" == prod ]] || usage
dry_run=false
case "${2:-}" in
  "") ;;
  --dry-run) dry_run=true ;;
  *) usage ;;
esac

here="$(cd "$(dirname "$0")" && pwd)"

# install RELEASE CHART VERSION REPO_URL: values.yaml, then <env>.yaml if it exists.
install() {
  local release="$1" chart="$2" version="$3" repo="$4"
  local args=(--repo "$repo" --version "$version" --namespace "$env" -f "$here/$release/values.yaml")
  if [[ -f "$here/$release/$env.yaml" ]]; then
    args+=(-f "$here/$release/$env.yaml")
  fi

  if $dry_run; then
    echo "--- $release $version ($env): render only"
    helm template "$release" "$chart" "${args[@]}" > /dev/null
    return
  fi

  echo "--- $release $version ($env)"
  helm upgrade --install "$release" "$chart" "${args[@]}" \
    --create-namespace --wait --timeout 10m
  # A chart's own smoke test, if it has one.
  helm test "$release" --namespace "$env" --logs
}

install nats nats "$NATS_CHART_VERSION" https://nats-io.github.io/k8s/helm/charts/
