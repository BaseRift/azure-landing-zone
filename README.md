# alz-platform

A right-sized Azure landing zone ("ALZ-lite") built with Terraform. It follows Microsoft's [Cloud Adoption Framework (CAF)](https://learn.microsoft.com/azure/cloud-adoption-framework/) and [Azure landing zone](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/) guidance, and its modules wrap [Azure Verified Modules (AVM)](https://azure.github.io/Azure-Verified-Modules/).

## About landing zones

A landing zone is the prepared environment that workloads "land" in. It sets up the things every workload needs, once, in a consistent way:

- **Governance:** management groups and Azure Policy, so rules apply automatically.
- **Management:** central logging and monitoring.
- **Connectivity:** a hub network that workload networks (spokes) connect to.
- **Identity:** who can do what, and where.

The full Azure landing zone reference architecture targets large enterprises. This project keeps the same principles with fewer moving parts.

## Layers

Each layer is a separate Terraform root module with its own state. Deploy them in order, because later layers read values from earlier ones.

| Layer | Purpose | Status |
|---|---|---|
| [`bootstrap`](bootstrap/) | Pipeline identities, and optional state storage. | Ready |
| `platform/10-governance` | Management group hierarchy and ALZ policies. | Planned |
| `platform/20-management` | Log Analytics workspace and data collection rules. | Planned |
| `platform/30-connectivity` | Hub virtual network, private Domain Name System (DNS) zones, and an optional firewall. | Planned |

## Repository layout

```
bootstrap/          pipeline identities + optional state storage (plain azurerm, local state)
modules/            wrapper modules over AVM
platform/           root modules, one state each (10-, 20-, 30-)
landing-zones/      one config file per workload, input to subscription vending
docs/               reference pages for management groups, subscriptions, and policies
docs/adr/           architecture decision records
```

## Prerequisites

| Tool | Purpose | Install on Windows |
|---|---|---|
| Terraform 1.9 or later | Deploys the infrastructure. | `winget install Hashicorp.Terraform` |
| Azure CLI | Signs you in to Azure. | `winget install Microsoft.AzureCLI` |
| TFLint | Finds Terraform mistakes that `validate` misses. | `winget install TerraformLinters.tflint` |
| terraform-docs | Generates the inputs and outputs tables in each README. | `winget install Terraform-docs.Terraform-docs` |
| Vale | Checks the writing style of docs and comments. | `winget install errata-ai.Vale` |

## Get started

1. Sign in to your tenant, and select the subscription:

   ```bash
   az login --tenant <tenant-id-or-domain>
   az account set --subscription <subscription-id>
   ```

2. Download the linter plugins and styles, once per clone:

   ```bash
   tflint --init
   vale sync
   ```

3. Deploy [`bootstrap`](bootstrap/README.md), then each layer in order.

## Checks

Run these commands from the repository root before each commit:

```bash
terraform fmt -recursive
tflint --recursive
vale .
terraform-docs -c .terraform-docs.yml <module-folder>
```

## Ship a change

From a feature branch, run:

```powershell
./scripts/ship.ps1 -Message "feat(bootstrap): add identities"
```

The script shows what will ship, asks you to type `yes`, and then commits, pushes, opens a pull request, and squash-merges it. It finishes on an updated `main` with the feature branch deleted. Run `Get-Help ./scripts/ship.ps1 -Detailed` for all options.

The script merges without waiting for a review, so review your changes before you run it.

## Design decisions

The [architecture decision records](docs/adr/README.md) explain each significant design decision.

## Reference

- [Management groups](docs/management-groups.md): what each group in the hierarchy is for, and where a subscription belongs.
- [Subscriptions](docs/subscriptions.md): the subscription model for customers, and the single subscription this project runs in today.
- [Policies](docs/policies.md): the policy assignments on each management group, and how policies work.
