# Policies

This page lists the Azure Policy assignments on each management group, and explains how policies work. Use it as a quick reference when someone asks why a request was denied, or why a resource shows as noncompliant.

`examples/demo/platform/30-governance` deploys these assignments through `avm-ptn-alz`. Every assignment comes from the official [ALZ library](https://github.com/Azure/Azure-Landing-Zones-Library) at release `platform/alz/2026.11.0`, except three custom assignments of built-in policies.

For the groups themselves, see [Management groups](management-groups.md).

## At a glance

| Group | Assignments | Full ALZ |
|---|---|---|
| `alz` | 11 (8 + 3 custom) | 17 |
| `alz-platform` | 4 | 40 |
| `alz-management` | 0 | 0 |
| `alz-connectivity` | 0 | 1 |
| `alz-identity` | 3 | 4 |
| `alz-security` | 0 | 0 |
| `alz-landingzones` | 9 | 53 |
| `alz-corp` | 5 | 5 |
| `alz-online` | 0 | 0 |
| `alz-sandbox` | 1 | 1 |
| `alz-decommissioned` | 1 | 1 |
| **Total** | **34** | **122** |

A subscription inherits the assignments of its group and every group above it. The management and connectivity subscriptions sit in child groups of `alz-platform`, so each gets the `alz` and `alz-platform` assignments: 15 in total.

## What policy adds to your resources

Some assignments change a resource after Terraform creates it, so the workload's code doesn't show the result. When you read a layer and wonder where a diagnostic setting or a DNS record comes from, look here first.

| When you create | Assignment | What it adds | Scope |
|---|---|---|---|
| A subscription | `Deploy-AzActivity-Log` | A diagnostic setting that sends the Activity log to the central workspace | `alz` |
| A subscription | `Deploy-MDFC-Config-H224` | The Defender for Cloud security contact and the export to the workspace, with every paid plan off | `alz` |
| A resource with logs, such as a key vault or a firewall | `Deploy-Diag-LogsCat` | A diagnostic setting named `setByPolicy-LogAnalytics` | `alz` |
| An App Service app or a Function App | `Deploy-Diag-AppService`, `Deploy-Diag-FunctionApp` | The same diagnostic setting. See [ADR 0016](adr/0016-app-service-diagnostics-through-policy.md). | `alz` |
| A VM or a scale set | `Deploy-VM-Monitoring`, `Deploy-VMSS-Monitoring` | The Azure Monitor Agent, the `10-management` identity, and a link to the data collection rule. Behind `enable_vm_monitoring`. | `alz-platform`, `alz-landingzones` |
| An Azure SQL database | `Deploy-SQL-TDE` | Transparent Data Encryption | `alz-landingzones` |
| A private endpoint | `Deploy-Private-DNS-Zones` | A DNS zone group that registers the endpoint in the hub's private DNS zone | `alz-corp` |

Each of these uses the `DeployIfNotExists` effect. It acts about 10 minutes after Azure creates the resource, and `terraform plan` doesn't show what it adds. Resources that existed before the assignment need [remediation](../examples/demo/platform/30-governance/README.md#run-remediation-after-apply).

When Terraform code relies on one of these, add a comment that names the assignment, so the reader knows where the missing piece comes from.

## Selection rules

- **Keep** guardrails that stop common, costly mistakes, such as public IP addresses on VMs, open RDP or SSH ports, or HTTP access to storage accounts.
- **Keep** the logging and security baseline policies, because they're free or cheap and they show up in every audit.
- **Drop** anything that turns on a paid service, such as Azure DDoS Protection, Microsoft Defender for Cloud plans, or backup vaults.
- **Drop** guardrails for services a small company probably doesn't use yet, such as AKS, Azure Synapse Analytics, or Azure Machine Learning. Add them when a customer starts to use the service.

The selection is this project's own recommendation, not official guidance. Microsoft's guidance on [tailoring the Azure landing zone architecture](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/tailoring-alz) supports adapting ALZ to your requirements.

## Assignments by group

### `alz`

| Assignment | What it does |
|---|---|
| `Deny-Classic-Resources` | Blocks classic (Azure Service Manager) resources. |
| `Deny-UnmanagedDisk` | Blocks VMs and scale sets that don't use managed disks. |
| `Deploy-AzActivity-Log` | Sends the Activity log to the central Log Analytics workspace. |
| `Deploy-Diag-LogsCat` | Turns on resource logs for supported resources, and sends them to Log Analytics. |
| `Deploy-MCSB2-Monitoring` | Audits resources against the Microsoft cloud security benchmark v2. |
| `Deploy-MDFC-Config-H224` | Configures Microsoft Defender for Cloud: the security contact and the export to Log Analytics. Every paid Defender plan is set to `Disabled`. See [Paid Defender plans](#paid-defender-plans). |
| `Audit-UnusedResources` | Flags unattached disks, unused public IP addresses, and empty App Service plans. |
| `Audit-ResourceRGLocation` | Flags resources in a different region from their resource group. |
| `Deploy-Diag-AppService` (custom) | Assigns the built-in policy that turns on resource logs for App Service apps, and sends them to Log Analytics. `Deploy-Diag-LogsCat` doesn't cover `microsoft.web/sites`. See [ADR 0016](adr/0016-app-service-diagnostics-through-policy.md). |
| `Deploy-Diag-FunctionApp` (custom) | Assigns the built-in policy that turns on resource logs for Function Apps, and sends them to Log Analytics. Like `Deploy-Diag-AppService`, it fills a gap in `Deploy-Diag-LogsCat`. |
| `Allowed-Locations` (custom) | Assigns the built-in **Allowed locations** policy. Permits Poland Central. The built-in policy already exempts the `global` location, which some services need. The ALZ library doesn't include a region restriction. |

### `alz-platform`

| Assignment | What it does |
|---|---|
| `Enforce-GR-KeyVault` | Applies Key Vault guardrails, such as soft delete and purge protection. |
| `Enforce-Subnet-Private` | Audits subnets that allow default outbound internet access. |
| `Deploy-VM-Monitoring` | Installs the Azure Monitor Agent on VMs and links the `10-management` data collection rule. Behind `enable_vm_monitoring`. See [VM monitoring](#virtual-machine-monitoring). |
| `Deploy-VMSS-Monitoring` | Installs the Azure Monitor Agent on virtual machine scale sets and links the `10-management` data collection rule. Behind `enable_vm_monitoring`. |

### `alz-management`

No assignments. The management subscription inherits from `alz` and `alz-platform`. Full ALZ has none here either.

### `alz-connectivity`

No assignments. The connectivity subscription inherits from `alz` and `alz-platform`. Full ALZ assigns `Enable-DDoS-VNET` here, which this project drops. See the next section.

### `alz-identity`

| Assignment | What it does |
|---|---|
| `Deny-MgmtPorts-Internet` | Blocks RDP and SSH access from the internet. |
| `Deny-Public-IP` | Blocks public IP addresses. |
| `Deny-Subnet-Without-Nsg` | Requires a network security group on every subnet. |

The group is empty until a customer adds an identity subscription. Full ALZ also assigns `Deploy-VM-Backup` here, which this project drops.

### `alz-security`

No assignments, like full ALZ. The group is empty until a customer adds a security subscription.

### `alz-landingzones`

| Assignment | What it does |
|---|---|
| `Deny-MgmtPorts-Internet` | Blocks RDP and SSH access from the internet. |
| `Deny-Subnet-Without-Nsg` | Requires a network security group on every subnet. |
| `Deny-IP-forwarding` | Blocks IP forwarding on network interfaces. |
| `Deny-Storage-http` | Requires HTTPS for storage accounts. |
| `Enforce-TLS-SSL-Q225` | Enforces TLS 1.2 or later across services. |
| `Enforce-GR-KeyVault` | Applies Key Vault guardrails, such as soft delete and purge protection. |
| `Deploy-SQL-TDE` | Turns on Transparent Data Encryption for SQL databases. It's free. |
| `Deploy-VM-Monitoring` | Installs the Azure Monitor Agent on VMs and links the `10-management` data collection rule. Behind `enable_vm_monitoring`. See [VM monitoring](#virtual-machine-monitoring). |
| `Deploy-VMSS-Monitoring` | Installs the Azure Monitor Agent on virtual machine scale sets and links the `10-management` data collection rule. Behind `enable_vm_monitoring`. |

### `alz-corp`

| Assignment | What it does |
|---|---|
| `Deny-Public-Endpoints` | Blocks public network access on PaaS services. |
| `Deny-Public-IP-On-NIC` | Blocks public IP addresses on network interfaces. |
| `Deny-HybridNetworking` | Blocks VPN, ExpressRoute, and Virtual WAN gateways in workloads, because connectivity belongs in the hub. |
| `Audit-PeDnsZones` | Flags private DNS zones created outside the hub. |
| `Deploy-Private-DNS-Zones` | Registers private endpoints in the hub's private DNS zones, which `20-connectivity` creates. |

### `alz-online`

No assignments. Workloads here inherit from `alz` and `alz-landingzones`, and public endpoints are allowed.

### `alz-sandbox`

| Assignment | What it does |
|---|---|
| `Enforce-ALZ-Sandbox` | Blocks resource types that could connect the sandbox to other networks, such as VPN gateways, and denies virtual network peering. |

### `alz-decommissioned`

| Assignment | What it does |
|---|---|
| `Enforce-ALZ-Decomm` | Denies new resources, except a short allowed list, and shuts down VMs. |

### Paid Defender plans

`Deploy-MDFC-Config-H224` turns each Defender plan on or off through a parameter, such as `enableAscForServers`. The ALZ library sets twelve of them to `Disabled` in its default values.

`enableAscForAI`, for Defender for AI Services, isn't in the library's default values, and the initiative's own default is `DeployIfNotExists`. Without an override, a remediation task would turn that paid plan on in every subscription. `examples/demo/platform/30-governance/main.tf` sets it to `Disabled` in `policy_assignments_to_modify`.

> [!CAUTION]
> After each library upgrade, check the initiative for new `enableAscFor*` parameters whose default is `DeployIfNotExists`, and set each one to `Disabled` in `main.tf`. Otherwise, the next remediation run turns that plan on.

### Virtual machine monitoring

`Deploy-VM-Monitoring` and `Deploy-VMSS-Monitoring` attach the `id-ama-prod-plc-001` identity to each VM, install the Azure Monitor Agent, and link the `dcr-vm-prod-plc-001` data collection rule. The rule sends performance counters, Windows warnings and errors, Security audit failures, and Linux syslog to the central workspace. See [ADR 0014](adr/0014-vm-monitoring-through-policy.md).

`examples/demo/platform/30-governance/main.tf` changes two library defaults:

- `enableProcessesAndDependencies` is `false`. The library sets `true`, which adds the Dependency Agent and its map data to every VM's ingestion.
- Each assignment's identity gets **Managed Identity Operator** on the agent identity. The policy needs it to attach the identity, and `avm-ptn-alz` can't grant it, because the identity sits outside the assignment's scope.

A workload that creates VMs in Terraform must attach the identity itself. Otherwise, the next apply removes it. See `examples/demo/workloads/corp-example-vm/main.tf`.

## Dropped assignments, and when to add them back

| Dropped | Why | Add it back when |
|---|---|---|
| `Enable-DDoS-VNET` | Attaches an Azure DDoS Network Protection plan to every virtual network, at about USD 3,000 a month. See [DDoS Protection pricing](https://azure.microsoft.com/pricing/details/ddos-protection/). | A customer needs DDoS Network Protection. Put it behind a feature flag. |
| `Deploy-MDEndpoints`, `Deploy-MDEndpointsAMA`, `Deploy-MDFC-OssDb`, `Deploy-MDFC-SqlAtp` | Turn on paid Defender plans. | A customer buys Defender for Cloud plans. |
| `Deploy-VM-Backup` | Creates Recovery Services vaults that you pay for. | A customer wants automatic VM backup. |
| `Deploy-VM-ChangeTrack`, `Deploy-VMSS-ChangeTrack`, `Deploy-vmArc-ChangeTrack` | Need their own data collection rule, and change tracking data adds ingestion cost. | A customer wants a record of software and configuration changes on VMs. |
| `Deploy-vmHybr-Monitoring` | Covers Azure Arc machines, which this project doesn't have. | A customer connects on-premises servers through Azure Arc. |
| `Deploy-SvcHealth-BuiltIn` | Needs an action group. | After `10-management` adds an action group. |
| `Deploy-ASC-Monitoring` | The v1 benchmark. This project keeps only v2 to avoid duplicate findings. | Not planned. |
| `Audit-ZoneResiliency`, `Audit-TrustedLaunch` | Add noise for a small, single-region setup. | A customer needs zone resilience or Trusted Launch. |
| `Enforce-ACSB` | Needs guest configuration extensions on every VM. | A customer needs the Azure compute security baseline. |
| `Enforce-Encrypt-CMK0` | Customer-managed keys add a lot of overhead. | A customer's compliance rules require customer-managed keys. |
| About 25 `Enforce-GR-*` service guardrails | Cover services a small company may never deploy. | A customer starts to use the service. |
| AKS policies, `Audit-AppGW-WAF`, `Deploy-AzSqlDb-Auditing`, `Enforce-ASR` | Cover services that aren't in scope yet, or add Log Analytics ingestion cost. | A customer starts to use AKS, Application Gateway, SQL auditing, or Azure Site Recovery. |

## Dependencies on later layers

Five `alz` assignments need the Log Analytics workspace that `10-management` creates: `Deploy-AzActivity-Log`, `Deploy-Diag-LogsCat`, `Deploy-Diag-AppService`, `Deploy-Diag-FunctionApp`, and `Deploy-MDFC-Config-H224`.

The workspace must exist before `30-governance` runs. The workspace ID is a policy parameter, and some of the policy identities' role assignments are created on the workspace itself. Azure can't create a role assignment on a resource that doesn't exist. `30-governance` looks the workspace up by name, so its plan fails early with `Resource not found` if `10-management` isn't deployed. See [ADR 0004](adr/0004-governance-last.md).

`Deploy-VM-Monitoring` and `Deploy-VMSS-Monitoring` need the data collection rule and the managed identity that `10-management` creates, for the same reason. `30-governance` looks both up by name.

`Deploy-Private-DNS-Zones` in `alz-corp` needs the private DNS zones from `20-connectivity`, and `avm-ptn-alz` creates role assignments on them. So `20-connectivity` deploys before `30-governance`. See [ADR 0004](adr/0004-governance-last.md).

## How policies work

### Effects

Each policy has an **effect** that decides what happens when a resource breaks the rule.

| Effect | What happens | Example |
|---|---|---|
| **Deny** | Azure rejects the request. The resource isn't created or changed. | `Deny-MgmtPorts-Internet` |
| **Audit** | Azure allows the request, and marks the resource as noncompliant. | `Audit-UnusedResources` |
| **AuditIfNotExists** | Azure allows the request, and flags it if a related setting is missing. | Many checks in `Deploy-MCSB2-Monitoring` |
| **Modify** | Azure changes the request before it saves it, for example, to set a property. | Parts of `Enforce-TLS-SSL-Q225` |
| **DeployIfNotExists** | Azure allows the resource, then deploys something next to it, such as a diagnostic setting. | `Deploy-Diag-LogsCat` |
| **DenyAction** | Azure blocks a specific action, such as delete, on existing resources. | None in this project |

Many ALZ policies take the effect as a parameter. You can start with Audit, check the results, and switch to Deny later.

### What a denied request looks like

Policy checks every create and update request that goes through Azure Resource Manager, whether it comes from the Azure portal, the Azure CLI, or Terraform.

With Terraform, `terraform plan` still succeeds, because it doesn't create anything. The error appears during `terraform apply`, and it names the assignment that blocked the request:

```
Error: creating Network Security Group Rule ...
  Status=403 Code="RequestDisallowedByPolicy"
  Message="Resource 'allow-rdp' was disallowed by policy.
  Policy identifiers: '[{"policyAssignment":{"name":"Deny-MgmtPorts-Internet" ...'"
```

### Resources that already exist

When you assign a new policy, Azure doesn't delete or change resources that already exist.

- **Deny:** Existing resources show as noncompliant. The next update to a noncompliant resource is denied until you fix it.
- **Audit:** Existing resources show as noncompliant.
- **Modify and DeployIfNotExists:** These act on new and updated resources only. To fix existing resources, start a **remediation task**.

`examples/demo/platform/30-governance/scripts/policy-remediation.ps1` creates the remediation tasks. Run it after each governance apply, and after you move a subscription into a management group. It's idempotent: it skips compliant policies, policies whose effect is no longer `DeployIfNotExists` or `Modify`, and policies that already have a running or recently finished task. Run it with `-WhatIf` first to see what it would create.

Audit findings, such as the Microsoft cloud security benchmark checks in `Deploy-MCSB2-Monitoring`, can't be remediated. Fix them by hand or in code.

### When evaluation happens

- **On every create or update.** Deny and Modify act immediately. DeployIfNotExists runs shortly after the resource is created.
- **After a new assignment.** Azure scans the scope. It can take up to a few hours for a large scope.
- **Every 24 hours.** Azure runs a full compliance scan.

### Where to see audit results

| Where | Best for |
|---|---|
| Azure portal: **Policy > Compliance** | The current state. Set the scope to `alz` to see the whole hierarchy, and select an assignment to see each noncompliant resource. |
| Azure portal: a resource's **Policies** page | The rules one resource passes or fails. |
| **Microsoft Defender for Cloud > Recommendations** | Security benchmark findings, with severity and steps to fix. It's free with foundational CSPM. |
| Azure CLI | Quick checks and scripts. |
| Log Analytics | History and alerts, after `10-management` exists. |

These Azure CLI commands are read-only:

```bash
# How many resources fail each assignment
az policy state summarize --management-group alz

# Every noncompliant resource, with the assignment that flagged it
az policy state list --management-group alz \
  --filter "complianceState eq 'NonCompliant'" \
  --query "[].{resource:resourceId, policy:policyAssignmentName}" -o table
```

Every Audit and Deny event is also written to the Activity log, which `Deploy-AzActivity-Log` sends to Log Analytics. Use this query to see who did what, and when:

```kusto
AzureActivity
| where OperationNameValue in~ ("Microsoft.Authorization/policies/audit/action",
                                "Microsoft.Authorization/policies/deny/action")
| project TimeGenerated, OperationNameValue, ResourceId, Caller
```

### When a policy is wrong for one resource

Sometimes a rule is right in general but wrong for one case. You have three options:

1. **Create an exemption.** It excludes one resource, resource group, or subscription from one assignment. Choose the category **Waiver** when you accept the risk, or **Mitigated** when you meet the intent another way. Set an expiry date.
2. **Set the enforcement mode to `DoNotEnforce`.** The assignment still reports, but it doesn't deny or deploy anything. Use it to test a new policy before you enforce it.
3. **Move the subscription to a better group.** For example, an internet-facing workload belongs in `alz-online`, not in `alz-corp` with an exemption.

## Learn more

- [Azure Policy definitions effect basics](https://learn.microsoft.com/azure/governance/policy/concepts/effect-basics)
- [Get compliance data of Azure resources](https://learn.microsoft.com/azure/governance/policy/how-to/get-compliance-data)
- [Remediate noncompliant resources](https://learn.microsoft.com/azure/governance/policy/how-to/remediate-resources)
- [Azure Policy exemption structure](https://learn.microsoft.com/azure/governance/policy/concepts/exemption-structure)
- [Azure Landing Zones Library](https://github.com/Azure/Azure-Landing-Zones-Library) on GitHub
