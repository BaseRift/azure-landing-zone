# 0014: Virtual machine monitoring through policy

- **Status:** Accepted
- **Date:** 2026-12-02

## Context

[ADR 0007](0007-diagnostics-through-policy.md) sends resource logs to the central workspace through `Deploy-Diag-LogsCat`. That doesn't cover VMs. A VM has no resource log categories, so its guest data, such as Windows events, syslog, and performance counters, needs the Azure Monitor Agent and a data collection rule. Before this decision, no VM sent guest logs anywhere, and you read events on the VM itself with Run Command.

You can install the agent in two ways:

- **In each workload**, as a VM extension and a data collection rule association. It's explicit, but every workload must remember it, and a missed VM sends nothing.
- **Through Azure Policy.** The ALZ library has `Deploy-VM-Monitoring` and `Deploy-VMSS-Monitoring`, which assign the built-in initiative **Enable Azure Monitor for VMs with Azure Monitoring Agent(AMA)** (`924bfe3a-762f-40e7-86dd-5c8b95eb09e6`) and its scale set version (`f5bf694c-cca7-4033-b883-3a23327d5485`). They attach a user-assigned identity, install the agent, and associate a data collection rule with each VM.

The ALZ guidance takes the policy route, with one shared identity and central rules. See [Azure Monitor Agent in Azure landing zones](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/management-monitor) and [Manage the Azure Monitor Agent](https://learn.microsoft.com/azure/azure-monitor/agents/azure-monitor-agent-manage).

## Decision

Install the agent through policy, the same way ADR 0007 handles diagnostic settings:

- `10-management` creates one user-assigned identity, `id-ama-prod-plc-001`, and one data collection rule, `dcr-vm-prod-plc-001`. The rule collects VM insights performance counters, Windows Application and System events at warning level or higher, Security audit failures, and Linux syslog at warning level or higher.
- `30-governance` assigns `Deploy-VM-Monitoring` and `Deploy-VMSS-Monitoring` at `alz-landingzones` and `alz-platform`, as full ALZ does, behind `enable_vm_monitoring`. It turns off the Dependency Agent (`enableProcessesAndDependencies = false`) to keep ingestion low.
- `30-governance` grants each assignment's identity **Managed Identity Operator** on `id-ama-prod-plc-001`. The policy attaches that identity to VMs, and Azure checks the assign permission on the identity itself. The identity sits in the management subscription, outside the scope where `avm-ptn-alz` grants the policy's own roles, and the policy parameter has no `assignPermissions` flag, so the module can't grant it.
- Workloads that create VMs in Terraform also attach `id-ama-prod-plc-001`. Otherwise, Terraform sees the identity that the policy added as drift and removes it on the next apply.

One rule serves Windows and Linux, because the policy associates exactly one rule. Each agent skips the sources for the other operating system.

## Consequences

- Every VM and scale set in a landing zone or platform subscription sends guest logs to the central workspace, including VMs that teams create outside Terraform. VMs in `alz-sandbox` don't.
- The agent, the rule, and the identity are free. Each VM adds Log Analytics ingestion cost, so the event filters stay narrow. Widen them in `10-management/locals.tf` when a customer needs more.
- Workloads depend on `10-management` for the identity, and each workload VM module needs the identity in `managed_identities`. A workload that forgets it fights the policy: each apply removes the identity, and each remediation adds it back.
- As in ADR 0007, the policy acts after Azure creates the VM, and a Terraform plan doesn't show the agent or the rule association. Existing VMs need a remediation task after the first governance apply.
- Change tracking (`Deploy-VM-ChangeTrack`) and Azure Arc machines (`Deploy-vmHybr-Monitoring`) stay off. They need their own rule and cost review.
