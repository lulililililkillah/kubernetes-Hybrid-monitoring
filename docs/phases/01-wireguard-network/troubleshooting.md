# Troubleshoot Phase 01

| Symptom | Check |
|---|---|
| No handshake | Verify AWS UDP 51820, the hub address and the public-key mapping. Confirm UDP egress on the spoke. Inspect `sudo wg show wg0 latest-handshakes` on the routers. |
| Handshake works and LAN ping fails | Check `ip -4 route get` on the test guest and router, the guest's gateway, `sysctl -n net.ipv4.ip_forward`, and counters from `sudo nft list table inet hybrid_lab`. Confirm the Windows guest uses the permanent VMware LAN segment. |
| Small packets pass and large packets stall | Compare DF ping sizes from both directions. Inspect ICMP return traffic and the configured `wg0` MTU. Record any lower measured limit before changing the plan. |
| Shared DNS works and AD names fail | Verify DC01 is authoritative and reachable on TCP and UDP 53. Compare a scoped query to the local resolver with the same query directly to DC01. |
| Internet access fails for a LAN guest | Check the guest default gateway, the router uplink address and NAT rule counters. The router resolver supplies DNS. Guest forwarding permits web ports and NTP to public destinations. |
| Session fails after SSH closure | Use the independently verified console or recovery path. Temporarily restore only the approved public operator /32 and check the Linux gateway's WireGuard source and hub TCP 22 rule. |

Run Linux diagnostics from the named Ubuntu router as the lead's regular administrator account. Use sudo for the firewall and WireGuard status commands.
