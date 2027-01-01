#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."

if (( $# != 2 )); then
    printf '%s\n' 'Usage: install-calico.sh KUBECONFIG CONTEXT' >&2
    exit 2
fi
kubectl_lab=(kubectl --kubeconfig "$1" --context "$2")
api=$("${kubectl_lab[@]}" config view --minify -o jsonpath='{.clusters[0].cluster.server}')
if [[ "$api" != https://10.20.0.20:6443 ]]; then
    printf '%s\n' 'Select the Windows site kubeadm context.' >&2
    exit 1
fi

release=https://raw.githubusercontent.com/projectcalico/calico/v3.33.1/manifests
"${kubectl_lab[@]}" apply --server-side -f "$release/operator-crds.yaml"
"${kubectl_lab[@]}" apply --server-side -f "$release/tigera-operator.yaml"
"${kubectl_lab[@]}" wait --for=condition=Established crd/installations.operator.tigera.io --timeout=3m
"${kubectl_lab[@]}" wait --for=condition=Available -n tigera-operator deployment/tigera-operator --timeout=5m
"${kubectl_lab[@]}" create configmap kubernetes-services-endpoint -n tigera-operator \
    --from-literal=KUBERNETES_SERVICE_HOST=10.20.0.20 --from-literal=KUBERNETES_SERVICE_PORT=6443 \
    --dry-run=client -o yaml | "${kubectl_lab[@]}" apply -f -
"${kubectl_lab[@]}" apply --server-side -f automation/kubeadm/calico.yml

# Calico creates the IPAM object asynchronously. Set strict affinity before joining Windows.
for _ in {1..36}; do
    if "${kubectl_lab[@]}" get ipamconfigurations default >/dev/null 2>&1; then
        "${kubectl_lab[@]}" patch ipamconfigurations default --type merge \
            --patch '{"spec":{"strictAffinity":true}}'
        exit 0
    fi
    sleep 5
done
printf '%s\n' 'Calico IPAM did not become available. Check the operator and Linux worker before joining Windows.' >&2
exit 1
