# 009 — Workload and runtime policy

## Context

We need consistent admission and meaningful security telemetry across two operating systems. CNI system components and Linux runtime instrumentation require privileges we can isolate.

## Options

Apply every rule globally on first deploy, use only default policies, or introduce enforcement by workload and namespace after testing each control.

## Choice

Start with workload namespace default-deny, allow documented flows, and verify the Linux and Windows paths. Enforce Pod Security Standards for workloads and document scoped system exceptions. Use Kyverno for signed image verification and selected Kubernetes resource policies. Start in audit before enforcing changes. Run Tetragon on compatible Linux nodes, use Sysmon and Windows event collection on Windows, and keep CNI HostProcess containers in system namespaces. [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/) · [Kyverno verifyImages](https://kyverno.io/policies/) · [Tetragon prerequisites](https://tetragon.io/docs/installation/) · [Microsoft Sysmon](https://learn.microsoft.com/en-us/sysinternals/downloads/sysmon)

## Consequences

Policy tests cover an allowed workload, denied unsigned image, denied lateral connection, and allowed proxy-to-invoice traffic. Validate host-level Windows traffic separately from pod policy. Provide rollback access during admission-controller or GitOps failure and require incident evidence for any temporary exception.
