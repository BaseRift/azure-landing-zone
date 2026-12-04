# Bootstrap

The bootstrap layer creates what must exist before the rest of the platform. That's the identities a future GitHub Actions pipeline signs in with, and the storage account for Terraform state.

You run it once, by hand, from your own machine. It uses plain `azurerm` resources instead of Azure Verified Modules (AVM), to keep its dependencies minimal.

## What it creates

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-bootstrap-prod-plc-001` | Holds everything in this layer. |
| Managed identity | `id-github-plan-prod-plc-001` | The pipeline runs `terraform plan` as this identity. It will get read-only roles. |
| Managed identity | `id-github-apply-prod-plc-001` | The pipeline runs `terraform apply` as this identity. It will get write roles. |
| Federated credential | `github-plan`, `github-apply` | Lets GitHub Actions sign in as each identity with OIDC, without stored secrets. |
| Storage account (off) | `sttfstateprodplc` plus four random characters | Remote Terraform state. Created only when `create_state_storage = true`. |
| Blob container (off) | `tfstate` | One state file per layer. |
| Role assignments (off) | `Storage Blob Data Contributor` | For both identities and the people in `local_operator_object_ids`. |

The identities and the resource group are free. The storage account costs well under one euro a month at this size.

## Key concepts

### Why bootstrap keeps local state

Every other layer will eventually store its state in the storage account this layer creates. Bootstrap can't store its state in a storage account that doesn't exist yet. That's the chicken-and-egg problem, so bootstrap always keeps a local `terraform.tfstate`. Back it up.

For now, all layers use local state. See [ADR 0002](../../../docs/adr/0002-local-state-first.md).

### Why two identities

The principle of least privilege says each actor gets only the permissions it needs. A pull request only needs to *read* Azure to produce a plan, so the `plan` identity gets read roles. Only the `apply` identity can change Azure, and only from the protected `prod` GitHub environment. If someone opens a malicious pull request, it can't change anything.

There's one deliberate exception. Both identities get `Storage Blob Data Contributor` on the state storage account, not only `apply`. Before `terraform plan` reads state, it locks it by taking a lease on the state blob, and Azure counts a lease as a write. The alternative is to give `plan` `Storage Blob Data Reader` and run `terraform plan -lock=false`, but an unlocked plan can show a stale diff while an apply runs. The accepted risk is that pull request code could overwrite or delete state files. Blob versioning and 30-day soft delete let you recover them.

### How OIDC federation works

A federated credential tells Microsoft Entra ID: "Trust a token from `token.actions.githubusercontent.com` if its subject is exactly this string." GitHub issues a short-lived token for each workflow run, and Azure exchanges it for an Azure token. There's no client secret to store, rotate, or leak.

The subject strings are:

- `plan`: `repo:<org>/<repo>:pull_request`
- `apply`: `repo:<org>/<repo>:environment:<environment>`, for example, `environment:prod`

The apply subject reuses the `environment` variable. When you build the pipeline, create a GitHub environment with the same name under **Settings > Environments**, and protect it with required reviewers.

### Why the storage account is behind a flag

`create_state_storage` defaults to `false`. With `count = var.create_state_storage ? 1 : 0`, Terraform creates zero or one storage account. That's the idiomatic way to make a single resource optional. For collections of resources, this repository uses `for_each` with maps instead.

When it's on, the storage account uses secure defaults:

- Transport Layer Security (TLS) 1.2 or later.
- No shared keys, so only Microsoft Entra ID sign-in works.
- No public blob access.
- Zone-redundant storage, blob versioning, and 30-day soft delete.

## Prerequisites

- Terraform 1.9 or later.
- Azure CLI, signed in with `az login --tenant <tenant>` to the tenant you want.
- The `Owner` role, or `Contributor` plus `User Access Administrator`, on the management subscription. Bootstrap lives there, as the ALZ accelerator recommends. See [ADR 0005](../../../docs/adr/0005-separate-platform-subscriptions.md). You need `User Access Administrator` only when `create_state_storage = true`, because of the role assignments.

## Usage

1. Copy the example variables file, and fill in your values:

   ```bash
   cd examples/demo/bootstrap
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

### Turn on remote state later

1. Set `create_state_storage = true`, and add your object ID to `local_operator_object_ids`.
2. Run `terraform plan -out tfplan` and `terraform apply tfplan`.
3. Copy the `state_storage_account_name` output into `backend.hcl` at the repository root.
4. Migrate each layer as described in [ADR 0002](../../../docs/adr/0002-local-state-first.md).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| azurerm | ~> 4.0 |
| random | ~> 3.6 |

## Providers

| Name | Version |
| ---- | ------- |
| azurerm | 4.81.0 |
| random | 3.9.1 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| naming | ../modules/naming | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_federated_identity_credential.github](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/federated_identity_credential) | resource |
| [azurerm_resource_group.bootstrap](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/resource_group) | resource |
| [azurerm_role_assignment.state_blob_writer](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/role_assignment) | resource |
| [azurerm_storage_account.state](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_account) | resource |
| [azurerm_storage_container.tfstate](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/storage_container) | resource |
| [azurerm_user_assigned_identity.github](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/user_assigned_identity) | resource |
| [random_string.storage_suffix](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/string) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| github\_org | GitHub organization or user that owns the repository the pipeline runs in. | `string` | n/a | yes |
| github\_repo | Name of the GitHub repository the pipeline runs in. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| subscription\_id | ID of the subscription that holds the bootstrap resources. | `string` | n/a | yes |
| create\_state\_storage | Create the storage account for remote Terraform state. Keep false while state is local. See docs/adr/0002. | `bool` | `false` | no |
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
| resource\_group\_name | Name of the bootstrap resource group. |
| state\_container\_name | Name of the state blob container, or null when create\_state\_storage is false. |
| state\_storage\_account\_name | Name of the state storage account, or null when create\_state\_storage is false. |
<!-- END_TF_DOCS -->
