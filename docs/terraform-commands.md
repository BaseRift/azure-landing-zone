# Terraform commands

A quick reference for running Terraform in this repository from your own machine.

## Before you start

Sign in to the right tenant, and check where you are:

```bash
az login --tenant <tenant-id>
az account show --query "{subscription:name, tenant:tenantId}" -o table
```

Layers use the tenant ID and subscription IDs in `examples/demo/shared.tfvars`, whatever the Azure CLI has selected. Check them before every plan.

## Deploy a layer

Run these commands inside the layer's folder, for example, `examples/demo/platform/30-governance`.

The commands find `examples/demo/shared.tfvars` with a relative path, and the path depends on how deep the layer's folder is:

| Folder | Path to the shared file |
|---|---|
| `examples/demo/bootstrap` | `../shared.tfvars` |
| `examples/demo/platform/<layer>` | `../../shared.tfvars` |
| `examples/demo/landing-zones/<landing-zone>` | `../../shared.tfvars` |
| `examples/demo/workloads/<workload>` | `../../shared.tfvars` |

The steps use `../../shared.tfvars`. In `bootstrap`, use `../shared.tfvars` instead.

1. Copy the example variables files the first time, and fill in your values. `examples/demo/shared.tfvars` holds the values that every layer shares, and the layer's `terraform.tfvars` holds the rest. Keep each value in one file only:

   ```bash
   cp ../../shared.tfvars.example ../../shared.tfvars   # once, for every layer
   cp ../../backend.hcl.example ../../backend.hcl       # once, for every layer
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Download the providers and modules, and connect to the layer's state in the bootstrap storage account. `backend.hcl` names the account, and each layer's `providers.tf` sets its own `key`. In `examples/demo/bootstrap`, run plain `terraform init`, because bootstrap keeps local state:

   ```bash
   terraform init "-backend-config=../../backend.hcl"
   ```

3. Format the code, and check it:

   ```bash
   terraform fmt -recursive
   terraform validate
   ```

4. Plan with the shared file, and save the plan to a file. In PowerShell, keep the quotes, or PowerShell splits the argument at the dot:

   ```bash
   terraform plan "-var-file=../../shared.tfvars" -out tfplan
   ```

5. Read the plan. Look at the summary line, and at every resource that's destroyed or replaced:

   ```
   Plan: 274 to add, 0 to change, 0 to destroy.
   ```

6. Apply exactly the plan you reviewed:

   ```bash
   terraform apply tfplan
   ```

> [!IMPORTANT]
> Always apply a saved plan file. `terraform apply` without a file makes a new plan, which can differ from the one you reviewed.

## Symbols in a plan

| Symbol | Means |
|---|---|
| `+` | Create |
| `~` | Update in place |
| `-/+` | Destroy, then create again (replace) |
| `-` | Destroy |
| `<=` | Read a data source |

A replace (`-/+`) deletes the resource. Find out why before you apply it. The plan marks the attribute that forces it with `# forces replacement`.

## Look around

These commands only read. They never change Azure or state:

| Command | Shows |
|---|---|
| `terraform state list` | Every resource that this layer manages |
| `terraform state show '<address>'` | One resource's attributes, for example, `terraform state show module.bootstrap.azurerm_resource_group.bootstrap` |
| `terraform output` | The layer's outputs |
| `terraform show tfplan` | A saved plan, again |
| `terraform providers` | The providers that the layer and its modules need |
| `terraform version` | The Terraform and provider versions |

## Other useful commands

| Command | When |
|---|---|
| `terraform init -upgrade` | After you change a provider or module version |
| `terraform plan -refresh-only` | To see what changed in Azure outside Terraform, without planning any changes |
| `terraform force-unlock <lock-id>` | Only when a run crashed and left a lock. Make sure nothing else is running first. |

## Commands to be careful with

These commands change Azure or state, and some can't be undone:

| Command | Risk |
|---|---|
| `terraform destroy` | Deletes everything that the layer manages |
| `terraform state rm` | Makes Terraform forget a resource. The resource stays in Azure, but Terraform stops managing it. |
| `terraform state mv` | Moves a resource to a new address in state. A wrong address can lead to a destroy and re-create. |
| `terraform import` | Brings an existing resource under Terraform's management |

Bootstrap's state is local, so back up its `terraform.tfstate` before you run any of them there. Every other layer's state is in the storage account, which keeps earlier versions of each state file for 30 days.

## Before you commit

Run these commands from the repository root:

```bash
terraform fmt -recursive
tflint --recursive
vale --glob='!**/{.terraform,.alzlib}/**' .
terraform-docs -c .terraform-docs.yml <layer-or-module-folder>
git status
```

Check that `git status` doesn't list `terraform.tfvars`, `*.tfstate`, or `tfplan`. `.gitignore` excludes them, but check anyway.

## Common errors

| Error | Usually means |
|---|---|
| `RequestDisallowedByPolicy` | A policy denied the request. The message names the assignment. See [Policies](policies.md). |
| `Error acquiring the state lock` | Another run is in progress, or a crashed run left a lock. |
| `AuthorizationFailed` | Your account lacks a role at that scope. |
| `Given variables file ../../shared.tfvars does not exist` | The `-var-file` path doesn't match the folder's depth. In `bootstrap`, use `../shared.tfvars`. See [Deploy a layer](#deploy-a-layer). |
| `Inconsistent dependency lock file` | Run `terraform init`, or `terraform init -upgrade` after a version change. |

## Learn more

- [Terraform CLI documentation](https://developer.hashicorp.com/terraform/cli)
- [Platform layers](../examples/demo/platform/README.md) in this repository
