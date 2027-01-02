#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

comment=hybrid-lab-permanent-lan

remove_tagged_rules() {
    local keep="$*" listing line
    local -a tokens
    local found i
    # Listing the table succeeds even when Docker has already removed its chain.
    listing=$(iptables -w 5 -S)
    while IFS= read -r line; do
        [[ "$line" == "-A DOCKER-USER "* && "$line" == *"$comment"* ]] || continue
        read -r -a tokens <<< "${line//\"/}"
        found=0
        for ((i = 0; i + 1 < ${#tokens[@]}; i++)); do
            if [[ ${tokens[i]} == --comment && ${tokens[i + 1]} == "$comment" ]]; then
                found=1
                break
            fi
        done
        (( found )) || continue
        [[ "${tokens[*]:2}" != "$keep" ]] || continue
        iptables -w 5 -D "${tokens[@]:1}"
    done <<< "$listing"
}

if (( $# == 1 )) && [[ $1 == --cleanup ]]; then
    remove_tagged_rules
    exit 0
elif (( $# != 0 )); then
    printf '%s\n' 'Usage: fedora-libvirt-bridge.sh [--cleanup]' >&2
    exit 2
fi

for ((attempt=0; attempt<30; attempt++)); do
    bridge=$(virsh -c qemu:///system net-info hybrid-lab-lan 2>/dev/null |
        awk '$1 == "Active:" { active = $2 == "yes" } $1 == "Bridge:" && active { print $2 }' || true)
    if [[ "$bridge" =~ ^virbr[0-9]+$ ]] && iptables -w 5 -S DOCKER-USER >/dev/null 2>&1; then
        # Keep the order used by iptables -S when comparing listed rules.
        rule=(-s 10.10.0.0/24 -d 10.10.0.0/24 -i "$bridge" -o "$bridge"
              -m physdev --physdev-is-bridged -m comment --comment "$comment" -j ACCEPT)
        if ! iptables -w 5 -C DOCKER-USER "${rule[@]}" 2>/dev/null; then
            iptables -w 5 -I DOCKER-USER 1 "${rule[@]}"
            iptables -w 5 -C DOCKER-USER "${rule[@]}"
        fi
        remove_tagged_rules "${rule[@]}"
        exit 0
    fi
    sleep 1
done

printf '%s\n' 'The permanent libvirt bridge or Docker DOCKER-USER chain is unavailable.' >&2
exit 1
