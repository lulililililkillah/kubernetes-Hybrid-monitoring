#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
if (( $# != 2 && $# != 4 )); then
    printf '%s\n' 'Usage: verify-linux.sh KUBECONFIG CONTEXT [SERVER_NODE CLIENT_NODE]' >&2
    exit 2
fi
if (( $# == 4 )) && [[ -z $3 || -z $4 || $3 == "$4" ]]; then
    printf '%s\n' 'Supply two distinct node names for the cross-node probe.' >&2
    exit 2
fi

kubectl_lab=(kubectl --kubeconfig "$1" --context "$2")
namespace="hybrid-smoke-$(date +%s)-$$"
service_host="smoke-server.$namespace.svc.cluster.local"
client_image='docker.io/library/busybox:1.37.0@sha256:5b0da975d434fb4475a57a353c505122dffbe8b066b7414a3a4391e20bc41028'
client_overrides=$(cat <<'JSON'
{
  "apiVersion": "v1",
  "spec": {
    "nodeSelector": {"kubernetes.io/os": "linux"},
    "automountServiceAccountToken": false,
    "securityContext": {
      "runAsNonRoot": true,
      "runAsUser": 65534,
      "seccompProfile": {"type": "RuntimeDefault"}
    },
    "containers": [{
      "name": "smoke-client",
      "securityContext": {
        "allowPrivilegeEscalation": false,
        "capabilities": {"drop": ["ALL"]}
      }
    }]
  }
}
JSON
)

"${kubectl_lab[@]}" get --raw=/readyz
printf '\n'
"${kubectl_lab[@]}" wait --for=condition=Ready node --all --timeout=5m
"${kubectl_lab[@]}" create namespace "$namespace"
cleanup_namespace() {
    local output found
    if ! output=$("${kubectl_lab[@]}" delete namespace "$namespace" \
        --ignore-not-found --wait=true --timeout=2m --request-timeout=20s 2>&1); then
        printf 'FAIL: could not delete namespace %s: %s\n' "$namespace" "$output" >&2
        return 1
    fi
    if ! found=$("${kubectl_lab[@]}" get namespace "$namespace" \
        --ignore-not-found -o name --request-timeout=20s); then
        printf 'FAIL: could not verify deletion of namespace %s.\n' "$namespace" >&2
        return 1
    fi
    if [[ -n "$found" ]]; then
        if ! "${kubectl_lab[@]}" wait --for=delete "namespace/$namespace" --timeout=2m --request-timeout=20s >/dev/null; then
            printf 'FAIL: namespace %s was not deleted within the timeout.\n' "$namespace" >&2
            return 1
        fi
        if ! found=$("${kubectl_lab[@]}" get namespace "$namespace" \
            --ignore-not-found -o name --request-timeout=20s); then
            printf 'FAIL: could not verify deletion of namespace %s.\n' "$namespace" >&2
            return 1
        fi
        if [[ -n "$found" ]]; then
            printf 'FAIL: namespace %s still exists after deletion.\n' "$namespace" >&2
            return 1
        fi
    fi
    return 0
}
cleanup() {
    local status=$?
    trap - EXIT
    set +e
    if ! cleanup_namespace; then
        if (( status == 0 )); then
            status=1
        fi
    fi
    if (( status == 0 )); then
        printf '%s\n' 'PASS: API, node readiness, CoreDNS service lookup, ClusterIP HTTP and temporary namespace cleanup.'
    fi
    exit "$status"
}
trap cleanup EXIT
"${kubectl_lab[@]}" -n "$namespace" apply -f automation/cluster-checks/service.yml
if (( $# == 4 )); then
    server_patch=$(jq -nc --arg node "$3" \
        '{spec:{template:{spec:{nodeSelector:{"kubernetes.io/hostname":$node}}}}}')
    "${kubectl_lab[@]}" -n "$namespace" patch deployment smoke-server --patch "$server_patch"
    client_overrides=$(jq -c --arg node "$4" '.spec.nodeSelector["kubernetes.io/hostname"] = $node' \
        <<< "$client_overrides")
fi
"${kubectl_lab[@]}" -n "$namespace" rollout status deployment/smoke-server --timeout=5m
"${kubectl_lab[@]}" -n "$namespace" run smoke-client --image "$client_image" --restart=Never \
    --override-type=strategic --overrides="$client_overrides" \
    --command -- sh -ec 'nslookup -type=A "$1." && wget -T 5 -qO- "http://$1:8080/hostname" && echo' sh "$service_host"
"${kubectl_lab[@]}" -n "$namespace" wait --for=jsonpath='{.status.phase}'=Succeeded pod/smoke-client --timeout=3m || {
    probe_status=$?
    "${kubectl_lab[@]}" -n "$namespace" get pods -o wide || true
    "${kubectl_lab[@]}" -n "$namespace" logs smoke-client || true
    exit "$probe_status"
}
"${kubectl_lab[@]}" -n "$namespace" logs smoke-client
if (( $# == 4 )); then
    "${kubectl_lab[@]}" -n "$namespace" get pods \
        -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName,PHASE:.status.phase
fi
