# Platform layers

This folder holds the layers that build the platform landing zone: the shared foundation that every workload uses.

## What a layer is

Each folder here is a **layer**: a Terraform root module that you deploy on its own. You run `terraform init`, `plan`, and `apply` inside the layer's folder, and each layer has its own state file.

| Term | Means | Example |
|---|---|---|
| Layer | A root module with its own state, deployed in order | `platform/30-governance` |
| Module | A reusable child module that layers call. It has no state of its own. | `modules/naming` |
| Platform | The set of layers that build the shared foundation | Everything in this folder |

HashiCorp calls a layer a root module. See [Modules overview](https://developer.hashicorp.com/terraform/language/modules). "Layer" is this project's term, not an official one.

`bootstrap/` is also a layer, but it lives outside this folder. It's a one-time setup step, not part of the landing zone.

## Deploy order

Deploy the layers in numeric order. A layer can depend on earlier layers, never on a later one. After the state migration, every layer also needs the state storage from `bootstrap`.

| Layer | Builds | Depends on |
|---|---|---|
| [`10-management`](10-management/) | Log Analytics workspace, and the data collection rule and identity that VM monitoring uses | Nothing |
| [`20-connectivity`](20-connectivity/) | Hub virtual network, private DNS zones, and optional firewall, Bastion, and gateways | Nothing |
| [`30-governance`](30-governance/) | Management groups, policy assignments, and the platform subscription placements | `10-management` and `20-connectivity`: some policy role assignments are created on the workspace and on the private DNS zones |

Order the layers by what their resources need, not by how important they seem. Governance comes last, because its policies need the workspace and the private DNS zones. See [ADR 0004](../../../docs/adr/0004-governance-last.md).

The numbers aren't a CAF standard. They show the deploy order, and the gaps leave room for new layers, such as `15-identity`, without renaming anything. The names match Azure landing zone [design areas](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-areas).

## State

Each layer keeps its own state, so:

- A mistake in one layer can't plan changes to another layer's resources.
- Plans are faster, because Terraform refreshes only one layer's resources.
- A future pipeline can give each layer only the permissions it needs.

For now, state is local: `terraform.tfstate` in each layer's folder. After the state migration, each layer stores its state as a separate blob, such as `30-governance.tfstate`, in the storage account that `bootstrap` creates. See [ADR 0002](../../../docs/adr/0002-local-state-first.md).

## Share values between layers

Layers can't reference each other's resources directly. When a layer needs a value from an earlier layer, use the first option that works:

1. Look up the resource by its deterministic name with a data source. `30-governance` does this for the Log Analytics workspace. If the resource is missing, the plan fails early with a clear error.
2. Build the resource ID from the name, only when nothing needs the resource to exist yet.
3. Read the earlier layer's outputs with a read-only `terraform_remote_state` data source.

## Files in every layer

| File | Holds |
|---|---|
| `providers.tf` | The Terraform and provider versions, and provider settings |
| `variables.tf` | Inputs, each with a description, a type, and validation where only some values are valid |
| `locals.tf` | Names and computed values |
| `main.tf` | Modules and resources |
| `outputs.tf` | Values that later layers or people need |
| `terraform.tfvars.example` | An example of the layer's own inputs. Copy it to the git-ignored `terraform.tfvars`. The tenant and subscription IDs come from `examples/demo/shared.tfvars`. |
| `README.md` | What the layer builds, and how to deploy it |
