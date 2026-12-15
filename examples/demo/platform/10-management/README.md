# 10-management

This root deploys the management layer of the demo: the central Log Analytics workspace, and the identity and data collection rule for VM monitoring. Deploy it first, before `30-governance`.

The resources, their cost, and their design are in [`modules/management`](../../../../modules/management/README.md). This root adds only what a module can't hold:

- **Providers.** `providers.tf` pins `azurerm` and `azapi` to your tenant and the management subscription, whatever the Azure CLI has selected.
- **Permanent delete.** A provider feature, described in [Permanent delete](#permanent-delete).

## Permanent delete

When Terraform destroys the workspace, Azure soft-deletes it for 14 days, and reserves its name. See [Delete and recover a Log Analytics workspace](https://learn.microsoft.com/azure/azure-monitor/logs/delete-workspace).

`permanently_delete_workspace_on_destroy` sets the `azurerm` provider's `permanently_delete_on_destroy` feature. It's `false` by default, so a destroy by mistake is still recoverable. Set it to `true` only for a planned replacement when you want to free the name right away, and set it back afterward. Terraform doesn't store provider settings in state, so the value counts in the same apply that destroys the workspace. A permanently deleted workspace and its data can't be recovered.

## Prerequisites

- Terraform 1.9 or later.
- Azure CLI, signed in to the right tenant with `az login --tenant <tenant-id>`.
- Contributor on the management subscription.

## Usage

1. Copy the example variables file, and fill in your values. The tenant and subscription IDs go in the shared file, `examples/demo/shared.tfvars`, so copy `shared.tfvars.example` there first if you haven't yet. See [ADR 0023](../../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

   ```bash
   cd examples/demo/platform/10-management
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init "-backend-config=../../backend.hcl"
   terraform fmt -recursive
   terraform validate
   terraform plan "-var-file=../../shared.tfvars" -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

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
| management | ../../../../modules/management | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| management\_subscription\_id | ID of the management subscription that holds the Log Analytics workspace. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the management resources, for example, polandcentral. | `string` | `"polandcentral"` | no |
| log\_daily\_quota\_gb | Daily ingestion cap in GB, or null for no cap. | `number` | `null` | no |
| log\_retention\_in\_days | How many days the workspace keeps data. | `number` | `30` | no |
| permanently\_delete\_workspace\_on\_destroy | Delete the workspace permanently when Terraform destroys or replaces it, so that its name is free right away. When false, Azure soft-deletes the workspace for 14 days, and you can recover it with its data. | `bool` | `false` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| ama\_identity\_id | Resource ID of the user-assigned identity for the Azure Monitor Agent. |
| log\_analytics\_workspace\_id | Resource ID of the central Log Analytics workspace. |
| log\_analytics\_workspace\_name | Name of the central Log Analytics workspace. |
| resource\_group\_name | Name of the management resource group. |
| vm\_data\_collection\_rule\_id | Resource ID of the data collection rule for VMs. |
<!-- END_TF_DOCS -->
