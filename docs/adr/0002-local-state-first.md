# 0002: Local Terraform state first

- **Status:** Accepted; remote state for every layer except bootstrap from [0024](0024-manual-deployment-workflows.md)
- **Date:** 2026-11-14

## Context

Terraform stores what it manages in a state file. Teams usually keep state in a remote backend, such as an Azure Storage account, so that several people and a CI/CD pipeline share one copy, with locking.

Right now, one person runs Terraform from one machine, and there's no pipeline. A remote backend adds a resource to create and secure first, and an extra concept to learn on day one.

## Decision

Keep state local for every layer during the local execution phase:

- Layers have no `backend` block. Terraform writes `terraform.tfstate` next to the code.
- `.gitignore` excludes `*.tfstate` and `*.tfstate.*`, so state never reaches Git.
- `bootstrap/` contains the state storage account, behind `create_state_storage = false`. When we're ready, we change the flag to `true`, apply, and migrate.

The `bootstrap/` layer keeps local state permanently, even after the migration. It creates the storage that holds the other layers' state, so it can't store its own state there first.

## Consequences

- **No locking.** Two Terraform runs at the same time can corrupt state. This is acceptable with one operator.
- **One copy.** If the disk fails, you lose the state, and you'd have to import resources back. Back up the `terraform.tfstate` files until we migrate.
- **State can hold sensitive values** in plain text. Keep the repository folder on an encrypted disk.
- **Migration is cheap.** For each layer, add the `backend "azurerm"` block, then run `terraform init -migrate-state -backend-config=../../backend.hcl`.
