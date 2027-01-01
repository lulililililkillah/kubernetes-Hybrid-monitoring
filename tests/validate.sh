#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

python3 -m unittest discover -s tests -v

for playbook in keys configure verify; do
    ansible-playbook -i automation/network/inventory.example.yml \
        --syntax-check "automation/network/$playbook.yml"
done

tofu fmt -check -recursive infra
for stack in infra/libvirt infra/aws; do
    tofu -chdir="$stack" init -backend=false -input=false -lockfile=readonly -no-color
    tofu -chdir="$stack" validate -no-color
done
