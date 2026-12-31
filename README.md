# Hybrid Kubernetes Lab

## About

We’re building a three-cluster Kubernetes platform across a Linux KVM host, a Windows host, and an AWS hub. The home sites connect over WireGuard without port forwarding. We use Talos and Cilium on Linux, run a Windows invoice service backed by Active Directory and SMB, and manage cluster workloads through GitOps.

Our test workload follows an order from the Linux API to the Windows invoice service in one distributed trace. In the capstone, we rebuild the Linux cluster from Git and backups, measure recovery time and data loss, then run 24 hours of load with a surprise site outage.

- [Lab guide, diagram, and progress tracker](docs/README.md)
- [Architecture and design decisions](docs/00-architecture/README.md)
- [Version pins and compatibility checks](docs/versions.md)
