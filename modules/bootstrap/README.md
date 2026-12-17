# bootstrap

This module creates what must exist before the rest of the platform. That's the identities the GitHub Actions workflows sign in with, their roles, and the storage account for Terraform state. See [ADR 0024](../../docs/adr/0024-manual-deployment-workflows.md).

You run its root once, by hand, from your own machine, before you deploy any platform layer. It uses plain `azurerm` resources instead of Azure Verified Modules (AVM), to keep its dependencies minimal.

## What it creates

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-bootstrap-prod-plc-001` | Holds everything in this layer. |
| Managed identity | `id-github-plan-prod-plc-001` | The deploy all and destroy all workflows run `terraform plan` as this identity. |
| Managed identity | `id-github-apply-prod-plc-001` | The deploy all and destroy all workflows run `terraform apply` as this identity. |
| Federated credential | `github-plan`, `github-apply` | Lets GitHub Actions sign in as each identity with OIDC, without stored secrets. |
| Role assignments | `Reader` for `plan`, `Owner` for `apply`, at the Tenant Root Group | What each workflow can do in Azure. Created when `assign_pipeline_roles = true`, the default. |
| Storage account (off) | `sttfstateprodplc` plus four random characters | Remote Terraform state. Created only when `create_state_storage = true`. |
| Blob container (off) | `tfstate` | One state file per layer. |
| Role assignments (off) | `Storage Blob Data Contributor` | For both identities and the people in `local_operator_object_ids`. |

## Cost

The identities, the role assignments, and the resource group are free. The storage account, when you turn on `create_state_storage`, costs well under USD 1 a month at this size, because state files are a few MB.

## Key concepts

### Why bootstrap keeps local state

Every other layer stores its state in the storage account this module creates. Bootstrap can't store its state in a storage account that doesn't exist yet. That's the chicken-and-egg problem, so bootstrap always keeps a local `terraform.tfstate`. Back it up.

See [ADR 0002](../../docs/adr/0002-local-state-first.md), and [ADR 0024](../../docs/adr/0024-manual-deployment-workflows.md) for the move to remote state.

### Why two identities

The principle of least privilege says each actor gets only the permissions it needs. A plan only needs to *read* Azure, so the `plan` identity gets `Reader`. Only the `apply` identity can change Azure, and only from a job in the `prod` GitHub environment.

`apply` gets `Owner`, not `Contributor`, because `30-governance` creates role assignments for policy identities, and `Contributor` can't. Both roles sit at the Tenant Root Group, because `30-governance` creates `alz` under it and moves subscriptions out of it. The ALZ accelerator uses the same two [built-in roles](https://azure.github.io/Azure-Landing-Zones/accelerator/faq/permissions/), one level lower, because its bootstrap creates the intermediate root first.

`Owner` at the Tenant Root Group can grant any Azure role, so treat `apply` as the most powerful identity in the tenant. Only `main` can reach the `prod` environment. A narrower option is `Contributor` plus `Role Based Access Control Administrator`, with a [condition](https://learn.microsoft.com/azure/role-based-access-control/delegate-role-assignments-overview) that lists the roles it may assign. Set `assign_pipeline_roles = false`, and assign those roles yourself.

There's one deliberate exception. Both identities get `Storage Blob Data Contributor` on the state storage account, not only `apply`. Before `terraform plan` reads state, it locks it by taking a lease on the state blob, and Azure counts a lease as a write. The alternative is to give `plan` `Storage Blob Data Reader` and run `terraform plan -lock=false`, but an unlocked plan can show a stale diff while an apply runs. The accepted risk is that code on `main` could overwrite or delete state files through the `plan` identity. Blob versioning and 30-day soft delete let you recover them.

### How OIDC federation works

A federated credential tells Microsoft Entra ID: "Trust a token from `token.actions.githubusercontent.com` if its subject is exactly this string." GitHub issues a short-lived token for each workflow run, and Azure exchanges it for an Azure token. There's no client secret to store, rotate, or leak.

Each subject starts with `github_subject_prefix`, which you copy from GitHub:

```bash
gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix
```

Don't build it by hand. Repositories created after July 15, 2026 use an immutable format with owner and repository IDs, such as `repo:contoso@123456/azure-landing-zone@654321`. Microsoft Entra ID compares the whole string exactly, so a subject in the older `repo:<owner>/<repo>` format never matches. See [GitHub's OIDC reference](https://docs.github.com/en/actions/reference/security/oidc).

The subjects are:

- `plan`: `<prefix>:ref:refs/heads/main`, for jobs on `main` with no GitHub environment.
- `apply`: `<prefix>:environment:<environment>`, for example, `environment:prod`.

The apply subject reuses the `environment` variable. Create a GitHub environment with the same name under **Settings > Environments**, and limit it to the `main` branch. When a sign-in fails, compare the subject in the error with the `github_oidc_subjects` output.

### Why the storage account is behind a flag

`create_state_storage` defaults to `false`. With `count = var.create_state_storage ? 1 : 0`, Terraform creates zero or one storage account. That's the idiomatic way to make a single resource optional. For collections of resources, this repository uses `for_each` with maps instead.

When it's on, the storage account uses secure defaults:

- Transport Layer Security (TLS) 1.2 or later.
- No shared keys, so only Microsoft Entra ID sign-in works.
- No public blob access.
- Zone-redundant storage, blob versioning, and 30-day soft delete.

## Usage

Call the module from a root module that keeps local state, and configure `azurerm` there with `storage_use_azuread = true`. The state storage account disables shared keys, so the provider must use Microsoft Entra ID to create the blob container. Modules can't hold provider blocks, so the root sets this. See [ADR 0019](../../docs/adr/0019-versioned-modules-and-demo-example.md).

[`examples/demo/bootstrap`](../../examples/demo/bootstrap/) is a complete root, with the deploy steps.

```hcl
provider "azurerm" {
  features {}

  subscription_id     = var.subscription_id
  storage_use_azuread = true
}

module "bootstrap" {
  source = "../../modules/bootstrap"

  owner                 = "platform-team"
  tenant_id             = var.tenant_id
  github_subject_prefix = "repo:contoso@123456/azure-landing-zone@654321"
  create_state_storage  = true
}
```

The identities trust GitHub Actions only. A customer that runs Azure Pipelines needs a different federated credential subject and issuer. See [ADR 0019](../../docs/adr/0019-versioned-modules-and-demo-example.md).

## Tests

`tests/unit.tftest.hcl` plans and applies the module with a mocked `azurerm` provider, so it needs no Azure sign-in and costs nothing. It checks the names, the OIDC subjects, the pipeline roles and their scope, the storage account name rules, and who gets access to state.

```bash
cd modules/bootstrap
terraform init
terraform test
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| azurerm | >= 4.0 |
| random | >= 3.6 |

## Providers

| Name | Version |
| ---- | ------- |
| azurerm | 5.16.0 |
| random | 3.9.1 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| naming | ../naming | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_federated_identity_credential.github](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/federated_identity_credential) | resource |
| [azurerm_resource_group.bootstrap](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group) | resource |
| [azurerm_role_assignment.pipeline](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_role_assignment.state_blob_writer](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_storage_account.state](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account) | resource |
| [azurerm_storage_container.tfstate](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_container) | resource |
| [azurerm_user_assigned_identity.github](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/user_assigned_identity) | resource |
| [random_string.storage_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| github\_subject\_prefix | Start of the OIDC subject that GitHub issues for the repository the pipeline runs in, for example, repo:contoso@123456/azure-landing-zone@654321. Read it with `gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix`. Repositories created after July 15, 2026 include owner and repository IDs, so don't build it by hand. See docs/adr/0024. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. The Tenant Root Group has the same ID, and the pipeline roles are assigned there. | `string` | n/a | yes |
| assign\_pipeline\_roles | Give the plan identity Reader and the apply identity Owner at the Tenant Root Group. Whoever applies bootstrap then needs to assign roles there, for example through elevated access. Set false to assign them another way. See docs/adr/0024. | `bool` | `true` | no |
| create\_state\_storage | Create the storage account for remote Terraform state. The deployment workflows need it. See docs/adr/0024. | `bool` | `false` | no |
| environment | Environment component of resource names. Also the name of the GitHub environment whose jobs can sign in as the apply identity. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| local\_operator\_object\_ids | Object IDs of Microsoft Entra users or groups that run Terraform locally. They get Storage Blob Data Contributor on the state storage account. | `list(string)` | `[]` | no |
| location | Azure region for the bootstrap resources, for example, polandcentral. | `string` | `"polandcentral"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| github\_identity\_client\_ids | Client IDs of the pipeline identities, keyed by stage (plan, apply). GitHub Actions uses them as AZURE\_CLIENT\_ID. |
| github\_identity\_principal\_ids | Principal (object) IDs of the pipeline identities, keyed by stage. Use them for Azure role assignments. |
| github\_oidc\_subjects | OIDC subjects each identity trusts, keyed by stage. Compare them with the subject in a failed sign-in's error message. |
| resource\_group\_name | Name of the bootstrap resource group. |
| state\_container\_name | Name of the state blob container, or null when create\_state\_storage is false. |
| state\_storage\_account\_name | Name of the state storage account, or null when create\_state\_storage is false. |
<!-- END_TF_DOCS -->
