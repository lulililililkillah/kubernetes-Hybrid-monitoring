#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

operator_values=()
if (( $# == 3 )) && [[ $3 == --single-node ]]; then
    operator_values=(--set operator.replicas=1)
elif (( $# != 2 )); then
    printf '%s\n' 'Usage: install-cilium.sh KUBECONFIG CONTEXT [--single-node]' >&2
    exit 2
fi

gateway_api_version=1.6.3
gateway_api_sha256=356c2b8e286a964dc20995435659ad1095386329974793af10bbfe3eff977fe5
cilium_chart_version=1.20.6
cilium_chart_sha256=f7039072dc5b78e038aa6327deb37f6e74f9a0a659b9a2113e9616aab750d46a

verify_sha256() {
    local expected=$1 path=$2 actual
    if [[ ! -f "$path" ]]; then
        printf 'Missing downloaded artifact: %s\n' "$path" >&2
        return 1
    fi
    actual=$(sha256sum "$path" | awk '{print $1}')
    if [[ "$actual" != "$expected" ]]; then
        printf 'Checksum mismatch for %s: expected %s, got %s\n' "$path" "$expected" "$actual" >&2
        return 1
    fi
}

config=$1
context=$2
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT
manifest="$workdir/gateway-api-${gateway_api_version}-standard-install.yaml"
chart="$workdir/cilium-${cilium_chart_version}.tgz"

curl --fail --silent --show-error --location \
    --output "$manifest" \
    "https://github.com/kubernetes-sigs/gateway-api/releases/download/v${gateway_api_version}/standard-install.yaml"
verify_sha256 "$gateway_api_sha256" "$manifest"
helm pull oci://quay.io/cilium/charts/cilium --version "$cilium_chart_version" \
    --destination "$workdir"
verify_sha256 "$cilium_chart_sha256" "$chart"
kubectl --kubeconfig "$config" --context "$context" apply --server-side -f "$manifest"
helm upgrade --install cilium "$chart" \
    --kubeconfig "$config" --kube-context "$context" --namespace kube-system \
    --values automation/talos/cilium-values.yml "${operator_values[@]}" --wait --timeout 12m
