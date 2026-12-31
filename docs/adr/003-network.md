# 003 — Routed WireGuard and site endpoints

## Context

Both sites are behind home NAT, possibly CGNAT. Cross-site control and application traffic must work without forwarding home ports.

## Options

Use site-to-site WireGuard through AWS, use only Kubernetes-level tunnels, or route whole cluster pod networks across the hub.

## Choice

Keep WireGuard hub-and-spoke and route each private VM LAN. Expose the order-to-invoice path as one TLS endpoint on the Windows Linux worker. Keep each CNI self-contained and apply local ingress and egress controls. Use [the network plan](../00-architecture/network.md) for addresses and allowed paths.

## Consequences

A hub failure partitions the sites. Each site can still reach its own workloads and use local admin access. DNS resolution, certificate trust, identity availability, MTU, and source-IP policy each get independent failure tests. Sustained home upload and replay traffic share the same link.
