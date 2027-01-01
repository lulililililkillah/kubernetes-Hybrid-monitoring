# Hybrid Kubernetes Lab

## About

This three-cluster Kubernetes lab spans a Linux KVM host, a Windows VMware Workstation Pro host, and an AWS hub. The home sites connect over WireGuard without port forwarding. Talos and Cilium run the Linux cluster. Active Directory and SMB back the Windows invoice service. GitOps manages the cluster workloads.

The test workload follows an order from the Linux API to the Windows invoice service in one distributed trace. The capstone measures recovery time and data loss during a Linux cluster rebuild from Git and backups, followed by 24 hours of load and a surprise site outage.

- [Lab guide, diagram, and progress tracker](docs/README.md)
- [Windows setup and VMware checklist](docs/phases/00-inventory/tasks-B.md)
- [Architecture and design decisions](docs/00-architecture/README.md)
- [Version pins and compatibility checks](docs/versions.md)
