# Linux lead — inventory and design review

1. On my **physical Linux host**, as **my regular user with system libvirt access**, check the selected VM storage pool and filesystem with the [verification commands](verify.md). Record the real pool path and capacity. Pick a plan for reaching the 160 GiB comfortable-tier target, or bring a measured thinner layout for review.
2. Compare my host’s routes and VM networks with the proposed home lab, WireGuard, pod and service CIDRs in the [network plan](../../00-architecture/network.md). Compare my findings with the Windows lead’s summary, including wider VPN prefixes. Update the design together if needed.
3. Check two plausible AWS regions against latency from both sites and obtain a current quote for the 8 GB starting bundle. Record the selected region, expected charges, and the hours reserved for the capstone. Keep the [cloud decision](../../adr/002-cloud-hub.md) within the $70 project budget.
4. Re-run the Windows guest connectivity checks alongside my friend while they drive. Have them independently review my Linux pool evidence, subnet comparison, and AWS estimate. Record differences and revise the decisions together.
