#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

python3 -m unittest discover -s tests -v

for playbook in keys configure verify; do
    ansible-playbook -i automation/network/inventory.example.yml \
        --syntax-check "automation/network/$playbook.yml"
done

for playbook in automation/kubeadm/prepare-linux.yml automation/k3s/install.yml; do
    ansible-playbook --syntax-check "$playbook"
done

for script in automation/talos/install-cilium.sh automation/kubeadm/install-calico.sh \
              automation/kubeadm/install-windows-proxy.sh automation/cluster-checks/verify-linux.sh \
              automation/network/fedora-libvirt-bridge.sh; do
    bash -n "$script"
done

tofu fmt -check -recursive infra
for stack in infra/libvirt infra/aws; do
    tofu -chdir="$stack" init -backend=false -input=false -lockfile=readonly -no-color
    tofu -chdir="$stack" validate -no-color
done
