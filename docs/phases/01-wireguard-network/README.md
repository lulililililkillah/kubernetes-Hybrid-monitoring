# Phase 01 — Route the lab through WireGuard

## Goal and production relevance

Connect the two home lab LANs through the AWS hub. Each gateway initiates its own outbound WireGuard connection, so the home routers require no port forwarding. Verify forwarding, private DNS and MTU independently so a working tunnel handshake cannot hide a broken application path.

## Prerequisites and time

Review the [address plan](../../00-architecture/network.md) and close the relevant [inventory checks](../00-inventory/inventory-results.md). Bring up the minimal gateway and hub substrate in [Phase 02](../02-infrastructure-as-code/README.md#bootstrap-order). Allow 4–6 hours elapsed, with 3–4 hours for the Linux lead and 2–3 hours for the Windows lead.

## Split and integration

- The [Linux lead](tasks-A.md) enrolls the AWS and Linux peers, controls AWS ingress, and verifies Linux-site routing.
- The [Windows lead](tasks-B.md) prepares the Ubuntu gateway on VMware and enrolls it as the Windows peer.
- Both leads compare the peer routes and run the [verification commands](verify.md) from both sites. Each lead repeats the other site's test with that operator present.

## Acceptance and deliverables

The automated checks must show the planned addresses, active firewall, local DNS answers, and working 1380-byte IPv4 packets through both spokes. Probe from guests as well as gateways to confirm LAN forwarding. Verify that a forbidden TCP flow reaches an active listener locally and fails across the tunnel. Commit the reviewed configuration and a sanitized evidence note with actual results and any unresolved gate.

## Rollback

Use each gateway's console or independent management link. On the affected Ubuntu router as an operator with sudo access, stop and disable `wg-quick@wg0.service` and `dnsmasq.service`. Stop and disable `lab-router-firewall.service`. For a fresh dedicated router, remove `/etc/sysctl.d/90-hybrid-lab-forwarding.conf` and restore `net.ipv4.ip_forward` to its documented preflight value. Then remove only the `inet hybrid_lab` table with `sudo nft delete table inet hybrid_lab`. If the hub already runs k3s or another network service, coordinate forwarding changes with that service's rollback. Preserve encrypted recovery copies of private keys outside the repo and restore the previous public firewall plan if modified.

## Stretch challenges

- Identify the highest working packet size from each site and record the effect on a long TLS response.
- Explain how each router distinguishes a lab subnet from the internet, then verify the route returned for an overlapping test prefix in an isolated fixture.
