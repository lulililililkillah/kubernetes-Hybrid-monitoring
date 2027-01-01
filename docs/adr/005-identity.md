# 005 — Identity federation and recovery access

## Context

Active Directory owns users and groups. The lab requires consistent authorization across three Kubernetes APIs, Grafana and three Argo CD instances. AD and Keycloak sit on opposite ends of the tunnel.

## Options

Federate all clients through Keycloak, duplicate identity independently at each site, or use a separate OIDC broker per cluster.

## Choice

Run Keycloak on the hub, read AD over LDAPS with certificate verification and a read-only bind account, and use a stable private HTTPS issuer. Verify issuer CA, discovery and JWKS reachability from every API server. Use separate clients and explicit group mapping. Grant local break-glass access using distribution-appropriate admin credentials and preserve private hypervisor/console access. Separate routine accounts from administrative accounts. [Keycloak Server Administration Guide](https://www.keycloak.org/docs/latest/server_admin/) · [Kubernetes authentication](https://kubernetes.io/docs/reference/access-authn-authz/authentication/)

## Consequences

New OIDC logins rely on the hub and usually AD. The identity checks measure cached authentication behavior and the maximum token lifetime. A loss of OIDC must leave local kubeconfig, local Argo CD, Grafana emergency access and console paths usable from their own locations. Prove group removal, negative RBAC checks, and emergency access in a disconnected exercise. gMSA and SMB use AD directly on the Windows LAN.
