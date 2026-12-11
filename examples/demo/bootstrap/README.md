# Bootstrap

This root deploys the bootstrap layer of the demo: the resource group, the two pipeline identities, and the optional state storage account. Deploy it first, once, by hand.

The resources and their design are in [`modules/bootstrap`](../../../modules/bootstrap/README.md). This root adds what a module can't hold: `providers.tf` pins `azurerm` to the management subscription, and turns on Microsoft Entra ID sign-in for storage data calls.

Bootstrap always keeps local state, in `terraform.tfstate` in this folder, because it creates the storage that other layers' state will live in. Back that file up. See [ADR 0002](../../../docs/adr/0002-local-state-first.md).

## Prerequisites

- Terraform 1.9 or later.
- Azure CLI, signed in with `az login --tenant <tenant>` to the tenant you want.
- The `Owner` role, or `Contributor` plus `User Access Administrator`, on the management subscription. Bootstrap lives there, as the ALZ accelerator recommends. See [ADR 0005](../../../docs/adr/0005-separate-platform-subscriptions.md). You need `User Access Administrator` only when `create_state_storage = true`, because of the role assignments.

## Usage

1. Copy the example variables file, and fill in your values. The tenant ID goes in the shared file, `examples/demo/shared.tfvars`, so copy `shared.tfvars.example` there first if you haven't yet. See [ADR 0023](../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

   ```bash
   cd examples/demo/bootstrap
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan "-var-file=../shared.tfvars" -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

## Turn on remote state later

1. Set `create_state_storage = true`, and add your object ID to `local_operator_object_ids`.
2. Run `terraform plan "-var-file=../shared.tfvars" -out tfplan` and `terraform apply tfplan`.
3. Copy the `state_storage_account_name` output into `backend.hcl` at the repository root.
4. Migrate each layer as described in [ADR 0002](../../../docs/adr/0002-local-state-first.md).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| azurerm | ~> 4.0 |
| random | ~> 3.6 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| bootstrap | ../../../modules/bootstrap | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| github\_org | GitHub organization or user that owns the repository the pipeline runs in. | `string` | n/a | yes |
| github\_repo | Name of the GitHub repository the pipeline runs in. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| subscription\_id | ID of the management subscription that holds the bootstrap resources. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| create\_state\_storage | Create the storage account for remote Terraform state. Off until the state migration. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| local\_operator\_object\_ids | Microsoft Entra object IDs of people who run Terraform locally and need to read and write state. | `list(string)` | `[]` | no |
| location | Azure region for the bootstrap resources. | `string` | `"polandcentral"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| github\_identity\_client\_ids | Client IDs of the pipeline identities, keyed by stage. GitHub Actions uses them as AZURE\_CLIENT\_ID. |
| github\_identity\_principal\_ids | Principal (object) IDs of the pipeline identities, keyed by stage. |
| resource\_group\_name | Name of the bootstrap resource group. |
| state\_container\_name | Name of the state blob container, or null when create\_state\_storage is false. |
| state\_storage\_account\_name | Name of the state storage account, or null when create\_state\_storage is false. |
<!-- END_TF_DOCS -->
