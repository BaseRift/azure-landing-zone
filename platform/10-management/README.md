# 10-management

The management layer creates the central Log Analytics workspace that every platform and workload resource sends its logs to. Deploy it first, before `20-governance`, because governance policies and their role assignments need the workspace. See [ADR 0004](../../docs/adr/0004-management-before-governance.md).

It wraps two AVM resource modules:

- [`Azure/avm-res-resources-resourcegroup`](https://registry.terraform.io/modules/Azure/avm-res-resources-resourcegroup/azurerm/0.5.0) for the resource group.
- [`Azure/avm-res-operationalinsights-workspace`](https://registry.terraform.io/modules/Azure/avm-res-operationalinsights-workspace/azurerm/0.5.1) for the workspace.

## What it creates

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-management-prod-plc-001` | Holds the management resources. |
| Log Analytics workspace | `log-management-prod-plc-001` | The central store for activity logs, resource logs, and Defender for Cloud exports. |
| Diagnostic setting | `diag-log-management-prod-plc-001` | Sends the workspace's own audit logs, such as who ran which query, to the workspace. |

`20-governance` looks the workspace up by these names, so keep them in step with `platform/20-governance/locals.tf`.

## Cost

The resource group is free. The workspace uses the `PerGB2018` pricing tier: you pay for each GB of data it ingests, and 30 days of retention are included. See [Azure Monitor pricing](https://azure.microsoft.com/pricing/details/monitor/).

A small platform with few resources ingests little data. The biggest sources are usually resource logs from busy services and VM logs, which this project doesn't collect yet.

## Key concepts

### Why not the ALZ management pattern module

AVM also has `Azure/avm-ptn-alz-management`, which builds the full ALZ management layer. It always creates an Automation account, and by default it adds a managed identity for the Azure Monitor Agent, three data collection rules, and Log Analytics solutions. ALZ-lite doesn't use any of them yet, because the VM monitoring policies are off. See [Policies](../../docs/policies.md).

The resource modules create only what's needed. You add data collection rules when you turn on VM monitoring.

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

If you don't need the old name, keep the default and change `instance` to `002` instead. The old workspace then stays recoverable for 14 days. Change `instance` in `20-governance` too, because governance looks the workspace up by name.

## Prerequisites

- Terraform 1.9 or later.
- Azure CLI, signed in to the right tenant with `az login --tenant <tenant-id>`.
- Contributor on the management subscription.

## Usage

1. Copy the example variables file, and fill in your values:

   ```bash
   cd platform/10-management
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
| log\_analytics\_workspace | Azure/avm-res-operationalinsights-workspace/azurerm | 0.5.1 |
| naming | ../../modules/naming | n/a |
| resource\_group | Azure/avm-res-resources-resourcegroup/azurerm | 0.5.0 |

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
| log\_analytics\_workspace\_id | Resource ID of the central Log Analytics workspace. 20-governance looks it up by name. |
| log\_analytics\_workspace\_name | Name of the central Log Analytics workspace. |
| resource\_group\_name | Name of the management resource group. |
<!-- END_TF_DOCS -->
