#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
if (( $# != 2 )); then
    printf '%s\n' 'Usage: verify-linux.sh KUBECONFIG CONTEXT' >&2
    exit 2
fi

kubectl_lab=(kubectl --kubeconfig "$1" --context "$2")
namespace="hybrid-smoke-$(date +%s)-$$"
client_image='docker.io/library/busybox:1.37.0@sha256:5b0da975d434fb4475a57a353c505122dffbe8b066b7414a3a4391e20bc41028'

"${kubectl_lab[@]}" get --raw=/readyz
"${kubectl_lab[@]}" wait --for=condition=Ready node --all --timeout=5m
"${kubectl_lab[@]}" create namespace "$namespace"
cleanup() {
    "${kubectl_lab[@]}" delete namespace "$namespace" --wait=false
}
trap cleanup EXIT
"${kubectl_lab[@]}" -n "$namespace" apply -f automation/cluster-checks/service.yml
"${kubectl_lab[@]}" -n "$namespace" rollout status deployment/smoke-server --timeout=5m
"${kubectl_lab[@]}" -n "$namespace" run smoke-client --image "$client_image" --restart=Never \
    --overrides='{"spec":{"nodeSelector":{"kubernetes.io/os":"linux"},"automountServiceAccountToken":false}}' \
    --command -- sh -ec 'nslookup smoke-server && wget -T 5 -qO- http://smoke-server:8080/hostname && echo'
if ! "${kubectl_lab[@]}" -n "$namespace" wait --for=jsonpath='{.status.phase}'=Succeeded pod/smoke-client --timeout=3m; then
    "${kubectl_lab[@]}" -n "$namespace" get pods -o wide
    "${kubectl_lab[@]}" -n "$namespace" logs smoke-client || true
    exit 1
fi
"${kubectl_lab[@]}" -n "$namespace" logs smoke-client
printf '%s\n' 'PASS: API, node readiness, CoreDNS service lookup and ClusterIP HTTP.'
