# Bootstrap

This root deploys the bootstrap layer of the demo: the resource group, the two pipeline identities and their roles, and the optional state storage account. Deploy it first, by hand. The deployment workflows never run it ([ADR 0024](../../../docs/adr/0024-manual-deployment-workflows.md)).

The resources and their design are in [`modules/bootstrap`](../../../modules/bootstrap/README.md). This root adds what a module can't hold: `providers.tf` pins `azurerm` to the management subscription, and turns on Microsoft Entra ID sign-in for storage data calls.

Bootstrap always keeps local state, in `terraform.tfstate` in this folder, because it creates the storage that other layers' state will live in. Back that file up. See [ADR 0002](../../../docs/adr/0002-local-state-first.md).

## Prerequisites

- Terraform 1.9 or later.
- Azure CLI, signed in with `az login --tenant <tenant>` to the tenant you want.
- The `Owner` role, or `Contributor` plus `User Access Administrator`, on the management subscription. Bootstrap lives there, as the ALZ accelerator recommends. See [ADR 0005](../../../docs/adr/0005-separate-platform-subscriptions.md).
- The right to assign roles at the Tenant Root Group, when `assign_pipeline_roles = true`, the default. A Global Administrator gets it by turning on [elevated access](https://learn.microsoft.com/azure/role-based-access-control/elevate-access-global-admin), which grants `User Access Administrator` at the root scope. Turn it off again after the apply.
- The GitHub CLI, signed in, to read your repository's OIDC subject prefix.

## Usage

1. Copy the example variables file, and fill in your values. The tenant ID goes in the shared file, `examples/demo/shared.tfvars`, so copy `shared.tfvars.example` there first if you haven't yet. See [ADR 0023](../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

   ```bash
   cd examples/demo/bootstrap
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Read your repository's OIDC subject prefix, and set it as `github_subject_prefix` in `terraform.tfvars`:

   ```bash
   gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix
   ```

3. Turn on elevated access in the Microsoft Entra admin center, under **Identity** > **Overview** > **Properties** > **Access management for Azure resources**. Then sign in again, so your token gets the new role:

   ```bash
   az login --tenant <tenant>
   ```

4. Initialize, check, and plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan "-var-file=../shared.tfvars" -out tfplan
   ```

5. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

6. Turn elevated access off again, in the same place.

## Turn on remote state

The deployment workflows need state storage ([ADR 0024](../../../docs/adr/0024-manual-deployment-workflows.md)).

1. Set `create_state_storage = true`, and add your object ID to `local_operator_object_ids`.
2. Run `terraform plan "-var-file=../shared.tfvars" -out tfplan` and `terraform apply tfplan`.
3. Copy `examples/demo/backend.hcl.example` to `examples/demo/backend.hcl`, and set `storage_account_name` to the `state_storage_account_name` output. Every other layer reads it at `terraform init`.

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
| github\_subject\_prefix | Start of the OIDC subject GitHub issues for the repository the pipeline runs in. Read it with `gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix`. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| subscription\_id | ID of the management subscription that holds the bootstrap resources. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| assign\_pipeline\_roles | Give the pipeline identities their roles at the Tenant Root Group. Needs elevated access when you apply. | `bool` | `true` | no |
| create\_state\_storage | Create the storage account for remote Terraform state. The deployment workflows need it. | `bool` | `false` | no |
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
| github\_oidc\_subjects | OIDC subjects each identity trusts, keyed by stage. |
| resource\_group\_name | Name of the bootstrap resource group. |
| state\_container\_name | Name of the state blob container, or null when create\_state\_storage is false. |
| state\_storage\_account\_name | Name of the state storage account, or null when create\_state\_storage is false. |
<!-- END_TF_DOCS -->
