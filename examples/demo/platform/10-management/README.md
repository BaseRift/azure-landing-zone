# 10-management

The management layer creates the central Log Analytics workspace that every platform and workload resource sends its logs to. It also creates the identity and the data collection rule that the Azure Monitor Agent uses on every VM. Deploy it first, before `30-governance`, because governance policies and their role assignments need the workspace. See [ADR 0004](../../../../docs/adr/0004-governance-last.md).

It wraps four AVM resource modules:

- [`Azure/avm-res-resources-resourcegroup`](https://registry.terraform.io/modules/Azure/avm-res-resources-resourcegroup/azurerm/0.5.0) for the resource group.
- [`Azure/avm-res-operationalinsights-workspace`](https://registry.terraform.io/modules/Azure/avm-res-operationalinsights-workspace/azurerm/0.5.1) for the workspace.
- [`Azure/avm-res-managedidentity-userassignedidentity`](https://registry.terraform.io/modules/Azure/avm-res-managedidentity-userassignedidentity/azurerm/0.6.0) for the Azure Monitor Agent identity.
- [`Azure/avm-res-insights-datacollectionrule`](https://registry.terraform.io/modules/Azure/avm-res-insights-datacollectionrule/azurerm/0.2.0) for the VM data collection rule.

## What it creates

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-management-prod-plc-001` | Holds the management resources. |
| Log Analytics workspace | `log-management-prod-plc-001` | The central store for activity logs, resource logs, and Defender for Cloud exports. |
| Diagnostic setting | `diag-log-management-prod-plc-001` | Sends the workspace's own audit logs, such as who ran which query, to the workspace. |
| User-assigned managed identity | `id-ama-prod-plc-001` | The identity that the Azure Monitor Agent signs in with on every VM. The VM monitoring policy attaches it. |
| Data collection rule | `dcr-vm-prod-plc-001` | Says what every VM sends to the workspace. The VM monitoring policy links it to each VM. |

`30-governance` and workloads look these up by name. `modules/naming` holds the names, so every layer uses the same ones.

## Cost

The resource group is free. The workspace uses the `PerGB2018` pricing tier: you pay for each GB of data it ingests, and 30 days of retention are included. See [Azure Monitor pricing](https://azure.microsoft.com/pricing/details/monitor/).

The identity and the data collection rule are free. The Azure Monitor Agent is free too, but each VM that it runs on adds ingestion.

| Item | Price in Poland Central | Source |
|---|---|---|
| Analytics logs ingestion | USD 2.99 per GB, after 5 GB free each month per billing account | [Azure retail prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices), December 2026 |
| Retention up to 30 days | Included | [Azure Monitor pricing](https://azure.microsoft.com/pricing/details/monitor/) |

A small platform with few resources ingests little data. The biggest sources are usually resource logs from busy services and VM logs. Each VM's volume depends on its events, so measure it after a day instead of guessing:

```kusto
Usage
| where TimeGenerated > ago(1d)
| where DataType in ("InsightsMetrics", "Event", "Syslog")
| summarize GB = sum(Quantity) / 1024 by DataType
```

If a table grows faster than you expect, narrow the filters in `locals.tf`.

## Key concepts

### Why not the ALZ management pattern module

AVM also has `Azure/avm-ptn-alz-management`, which builds the full ALZ management layer. It always creates an Automation account, and by default it adds a managed identity for the Azure Monitor Agent, three data collection rules, and Log Analytics solutions.

The resource modules create only what's needed: one identity and one rule. The rule's VM insights counters copy the pattern module's, so the VM insights charts in the Azure portal work the same way.

### What the data collection rule collects

The `Deploy-VM-Monitoring` policy in `30-governance` links one rule to each VM, so this rule has to serve every VM, on Windows and on Linux. It has no `kind`, and each agent skips the sources for the other operating system. See [ADR 0014](../../../../docs/adr/0014-vm-monitoring-through-policy.md).

| Source | Filter | Table |
|---|---|---|
| VM insights performance counters | Every 60 seconds | `InsightsMetrics` |
| Windows Application and System logs | Critical, Error, and Warning | `Event` |
| Windows Security log | Audit failures only, such as failed sign-ins (event 4625) | `Event` |
| Linux syslog | Warning and more severe, every facility | `Syslog` |

The filters keep ingestion low for a small company. They aren't a security monitoring baseline: successful sign-ins and most Security events stay on the VM. A customer that adds Microsoft Sentinel needs a separate rule with the `Microsoft-SecurityEvent` stream.

Check that a VM sends data:

```kusto
Heartbeat
| where Computer has "corpex"
| summarize LastSeen = max(TimeGenerated) by Computer, Category
```

### Secure defaults

| Setting | Value | Why |
|---|---|---|
| Local authentication (shared keys) | Off | Agents and diagnostic settings sign in with Microsoft Entra ID. Nobody can use a leaked workspace key. |
| Ingestion and query over the public internet | On | The module turns these off by default, which works only with an Azure Monitor Private Link Scope. Without one, you couldn't query logs in the Azure portal. Microsoft Entra ID and Azure RBAC still control access. |
| Resource-context access | On | People can read logs for the resources they already have access to, without access to the whole workspace. |

### Daily cap

`log_daily_quota_gb` is off by default. When a workspace reaches its cap, it stops collecting **all** data until the next day, including security logs. Turn it on only when cost matters more than complete logs, and set an alert on the cap.

### Soft delete and permanent delete

When Terraform destroys the workspace, Azure soft-deletes it for 14 days. During that time, you can recover the workspace with its data, but Azure reserves its name. See [Delete and recover a Log Analytics workspace](https://learn.microsoft.com/azure/azure-monitor/logs/delete-workspace).

`permanently_delete_workspace_on_destroy` sets the `azurerm` provider's `permanently_delete_on_destroy` feature. It's `false` by default, so a destroy by mistake is still recoverable. Set it to `true` only for a planned replacement when you want to free the name right away, and set it back afterward. Terraform doesn't store provider settings in state, so the value counts in the same apply that destroys the workspace. A permanently deleted workspace and its data can't be recovered.

If you don't need the old name, keep the default and change `instance` to `002` instead. The old workspace then stays recoverable for 14 days. Change `instance` in `30-governance` too, because governance looks the workspace up by name.

## Prerequisites

- Terraform 1.9 or later.
- Azure CLI, signed in to the right tenant with `az login --tenant <tenant-id>`.
- Contributor on the management subscription.

## Usage

1. Copy the example variables file, and fill in your values:

   ```bash
   cd examples/demo/platform/10-management
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

The plan shows a `Deprecated value used` warning from inside the resource group module. It refers to an `azapi` attribute that the AVM module still sets, and you can ignore it.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| azapi | ~> 2.12 |
| azurerm | ~> 4.36 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| ama\_identity | Azure/avm-res-managedidentity-userassignedidentity/azurerm | 0.6.0 |
| log\_analytics\_workspace | Azure/avm-res-operationalinsights-workspace/azurerm | 0.5.1 |
| naming | ../../modules/naming | n/a |
| resource\_group | Azure/avm-res-resources-resourcegroup/azurerm | 0.5.0 |
| vm\_data\_collection\_rule | Azure/avm-res-insights-datacollectionrule/azurerm | 0.2.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| management\_subscription\_id | ID of the management subscription that holds the Log Analytics workspace. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the management resources, for example, polandcentral. | `string` | `"polandcentral"` | no |
| log\_daily\_quota\_gb | Daily ingestion cap in GB, or null for no cap. When the workspace reaches the cap, it stops collecting all data, including security logs, until the next day. | `number` | `null` | no |
| log\_retention\_in\_days | How many days the workspace keeps data. 30 stays within the retention included in the ingestion price. | `number` | `30` | no |
| permanently\_delete\_workspace\_on\_destroy | Delete the workspace permanently when Terraform destroys or replaces it, so that its name is free right away. When false, Azure soft-deletes the workspace for 14 days, and you can recover it with its data. | `bool` | `false` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| ama\_identity\_id | Resource ID of the user-assigned identity for the Azure Monitor Agent. 30-governance and workloads look it up by name. |
| log\_analytics\_workspace\_id | Resource ID of the central Log Analytics workspace. 30-governance looks it up by name. |
| log\_analytics\_workspace\_name | Name of the central Log Analytics workspace. |
| resource\_group\_name | Name of the management resource group. |
| vm\_data\_collection\_rule\_id | Resource ID of the data collection rule for VMs. 30-governance looks it up by name. |
<!-- END_TF_DOCS -->
