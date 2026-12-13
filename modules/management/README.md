# management

This module creates the central Log Analytics workspace that every platform and workload resource sends its logs to. It also creates the identity and the data collection rule that the Azure Monitor Agent uses on every VM. It's the `10-management` platform layer. Call it from a root module that you deploy first, before `30-governance`, because governance policies and their role assignments need the workspace. See [ADR 0004](../../docs/adr/0004-governance-last.md).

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

The resource group is free. The workspace uses the `PerGB2018` pricing tier: you pay for each GB of data it ingests, and 31 days of retention are included. The workspace keeps data for 30 days by default. See [Azure Monitor pricing](https://azure.microsoft.com/pricing/details/monitor/).

The identity and the data collection rule are free. The Azure Monitor Agent is free too, but each VM that it runs on adds ingestion.

| Item | Price in Poland Central | Source |
|---|---|---|
| Analytics logs ingestion | USD 2.99 per GB, after 5 GB free each month per billing account | [Azure retail prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices), December 2026 |
| Retention up to 31 days | Included | [Azure Monitor pricing](https://azure.microsoft.com/pricing/details/monitor/) |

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

The `Deploy-VM-Monitoring` policy in `30-governance` links one rule to each VM, so this rule has to serve every VM, on Windows and on Linux. It has no `kind`, and each agent skips the sources for the other operating system. See [ADR 0014](../../docs/adr/0014-vm-monitoring-through-policy.md).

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

### Soft delete

When Terraform destroys the workspace, Azure soft-deletes it for 14 days. During that time, you can recover the workspace with its data, but Azure reserves its name. See [Delete and recover a Log Analytics workspace](https://learn.microsoft.com/azure/azure-monitor/logs/delete-workspace).

To free the name right away, the root module sets the `azurerm` provider's `permanently_delete_on_destroy` feature. A module can't set it, because modules have no provider blocks. The [demo root](../../examples/demo/platform/10-management/README.md#permanent-delete) shows how. If you don't need the old name, change `instance` to `002` instead, and change it in the governance layer too, because governance looks the workspace up by name.

## Usage

Call the module from a root module that configures the `azurerm` and `azapi` providers for the management subscription. [`examples/demo/platform/10-management`](../../examples/demo/platform/10-management/) is a complete root.

```hcl
module "management" {
  source = "../../modules/management"

  subscription_id = var.management_subscription_id
  owner           = "platform-team"

  # Optional. These are the defaults.
  location              = "polandcentral"
  log_retention_in_days = 30
  log_daily_quota_gb    = null
  enable_telemetry      = false
}
```

To use a release from another repository, set `source` to `git::https://github.com/BaseRift/azure-landing-zone.git//modules/management?ref=<tag>`. See [ADR 0019](../../docs/adr/0019-versioned-modules-and-demo-example.md).

The plan shows a `Deprecated value used` warning from inside the resource group module. It refers to an `azapi` attribute that the AVM module still sets, and you can ignore it.

## Tests

`tests/unit.tftest.hcl` plans the module with mocked `azurerm` and `azapi` providers, so it needs no Azure sign-in. It checks the names that other layers look up, the workspace ID that the workspace's own diagnostic setting points to, the tags, and the input validation. Run `terraform init` and `terraform test` in this folder.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| azapi | >= 2.12 |
| azurerm | >= 4.36 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| ama\_identity | Azure/avm-res-managedidentity-userassignedidentity/azurerm | 0.6.0 |
| log\_analytics\_workspace | Azure/avm-res-operationalinsights-workspace/azurerm | 0.5.1 |
| naming | ../naming | n/a |
| resource\_group | Azure/avm-res-resources-resourcegroup/azurerm | 0.5.0 |
| vm\_data\_collection\_rule | Azure/avm-res-insights-datacollectionrule/azurerm | 0.2.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| subscription\_id | ID of the management subscription. Use the subscription that the caller's providers deploy to: the module builds the workspace's resource ID from it. | `string` | n/a | yes |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the management resources, for example, polandcentral. | `string` | `"polandcentral"` | no |
| log\_daily\_quota\_gb | Daily ingestion cap in GB, or null for no cap. When the workspace reaches the cap, it stops collecting all data, including security logs, until the next day. | `number` | `null` | no |
| log\_retention\_in\_days | How many days the workspace keeps data. 30 stays within the retention included in the ingestion price. | `number` | `30` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| ama\_identity\_id | Resource ID of the user-assigned identity for the Azure Monitor Agent. The governance layer and workloads look it up by name. |
| ama\_identity\_name | Name of the user-assigned identity for the Azure Monitor Agent. |
| log\_analytics\_workspace\_id | Resource ID of the central Log Analytics workspace. The governance layer looks it up by name. |
| log\_analytics\_workspace\_name | Name of the central Log Analytics workspace. |
| resource\_group\_name | Name of the management resource group. |
| vm\_data\_collection\_rule\_id | Resource ID of the data collection rule for VMs. The governance layer looks it up by name. |
| vm\_data\_collection\_rule\_name | Name of the data collection rule for VMs. |
<!-- END_TF_DOCS -->
