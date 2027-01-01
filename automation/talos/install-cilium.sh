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

config=$1
context=$2
kubectl --kubeconfig "$config" --context "$context" apply --server-side \
    -f https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.3/standard-install.yaml
helm upgrade --install cilium oci://quay.io/cilium/charts/cilium --version 1.20.6 \
    --kubeconfig "$config" --kube-context "$context" --namespace kube-system \
    --values automation/talos/cilium-values.yml "${operator_values[@]}" --wait --timeout 12m
