#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

for ((attempt=0; attempt<30; attempt++)); do
    bridge=$(virsh -c qemu:///system net-info hybrid-lab-lan 2>/dev/null |
        awk '$1 == "Active:" { active = $2 == "yes" } $1 == "Bridge:" && active { print $2 }' || true)
    if [[ "$bridge" =~ ^virbr[0-9]+$ ]] && iptables -w 5 -S DOCKER-USER >/dev/null 2>&1; then
        rule=(-i "$bridge" -o "$bridge" -s 10.10.0.0/24 -d 10.10.0.0/24
              -m physdev --physdev-is-bridged -m comment --comment hybrid-lab-permanent-lan -j ACCEPT)
        iptables -w 5 -C DOCKER-USER "${rule[@]}" 2>/dev/null ||
            iptables -w 5 -I DOCKER-USER 1 "${rule[@]}"
        exit 0
    fi
    sleep 1
done

printf '%s\n' 'The permanent libvirt bridge or Docker DOCKER-USER chain is unavailable.' >&2
exit 1
