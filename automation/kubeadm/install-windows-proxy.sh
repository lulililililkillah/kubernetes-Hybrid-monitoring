#!/usr/bin/env bash
set -euo pipefail
if (( $# != 2 )); then
    printf '%s\n' 'Usage: install-windows-proxy.sh KUBECONFIG CONTEXT' >&2
    exit 2
fi
kubectl_lab=(kubectl --kubeconfig "$1" --context "$2")
api=$("${kubectl_lab[@]}" config view --minify -o jsonpath='{.clusters[0].cluster.server}')
if [[ "$api" != https://10.20.0.20:6443 ]]; then
    printf '%s\n' 'Select the Windows site kubeadm context.' >&2
    exit 1
fi

revision=f2c8b58bcdefb05cea41b57a3ea91973a678fe4a
url="https://raw.githubusercontent.com/kubernetes-sigs/sig-windows-tools/$revision/hostprocess/calico/kube-proxy/kube-proxy.yml"
proxy_image='sigwindowstools/kube-proxy:v1.36.8-calico-hostprocess@sha256:d086935eead928093f3df84a645921d254699dbe00fb3bac9ee4d358e48ca98f'
curl --fail --show-error --location "$url" |
    sed "s|sigwindowstools/kube-proxy:KUBE_PROXY_VERSION-calico-hostprocess|$proxy_image|" |
    "${kubectl_lab[@]}" apply --server-side -f -
