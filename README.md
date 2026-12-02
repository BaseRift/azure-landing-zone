# BaseRift

BaseRift is a right-sized Azure landing zone built with Terraform. It follows Microsoft's [Cloud Adoption Framework (CAF)](https://learn.microsoft.com/azure/cloud-adoption-framework/) and [Azure landing zone](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/) guidance, and its modules wrap [Azure Verified Modules (AVM)](https://azure.github.io/Azure-Verified-Modules/).

It's built for small businesses and designed to grow with them into medium-sized ones. The defaults fit a small company, and feature flags let you turn on more as you grow, such as Azure Firewall, VPN gateways, or more policies.

## About landing zones

A landing zone is the prepared environment that workloads "land" in. It sets up the things every workload needs, once, in a consistent way:

- **Governance:** management groups and Azure Policy, so rules apply automatically.
- **Management:** central logging and monitoring.
- **Connectivity:** a hub network that workload networks (spokes) connect to.
- **Identity:** who can do what, and where.

The full Azure landing zone reference architecture targets large enterprises. This project keeps the same principles with fewer moving parts.

## Layers

Each layer is a separate Terraform root module with its own state. Deploy them in order, because later layers read values from earlier ones.

The three platform layers cover four of the eight ALZ design areas. See [Design area coverage](docs/platform-areas.md#design-area-coverage) for the other four, and what's planned.

| Layer | Purpose | Status |
|---|---|---|
| [`bootstrap`](bootstrap/) | Pipeline identities, and optional state storage. | Ready |
| [`platform/10-management`](platform/10-management/) | Log Analytics workspace. Data collection rules come later. | Ready |
| [`platform/20-connectivity`](platform/20-connectivity/) | Hub virtual network, private Domain Name System (DNS) zones, and optional firewall, Bastion, and gateways. | Ready |
| [`platform/30-governance`](platform/30-governance/) | Management group hierarchy, ALZ policies, and every subscription placement. Needs `10-management` and `20-connectivity`. | Ready |
| [`landing-zones/corp-example`](landing-zones/corp-example/) | Example corp landing zone: a spoke network peered to the hub, built with [`modules/subscription-vending`](modules/subscription-vending/). Needs `30-governance` to place its subscription first. | Ready |
| [`workloads/corp-example-vm`](workloads/corp-example-vm/) | Example workload: a small Windows VM in the corp spoke, and the optional public documentation site on Azure Static Web Apps. Needs `landing-zones/corp-example`. | Ready |

## Repository layout

```
bootstrap/          pipeline identities + optional state storage (plain azurerm, local state)
modules/            wrapper modules over AVM
platform/           root modules, one state each (10-, 20-, 30-)
landing-zones/      one root module per landing zone, each a call to modules/subscription-vending (ADR 0012)
workloads/          workload root modules that deploy into a landing zone
site/               the public documentation site, built from the Markdown docs (ADR 0013)
docs/               reference pages for management groups, subscriptions, and policies
docs/adr/           architecture decision records
```

Folders in `bootstrap/` and `platform/` are *layers*: root modules that you deploy, each with its own state. Folders in `modules/` are child modules that layers call, and you never deploy them directly. See [Platform layers](platform/README.md).

## Prerequisites

| Tool | Purpose | Install on Windows |
|---|---|---|
| Terraform 1.9 or later | Deploys the infrastructure. | `winget install Hashicorp.Terraform` |
| Azure CLI | Signs you in to Azure. | `winget install Microsoft.AzureCLI` |
| TFLint | Finds Terraform mistakes that `validate` misses. | `winget install TerraformLinters.tflint` |
| terraform-docs | Generates the inputs and outputs tables in each README. | `winget install Terraform-docs.Terraform-docs` |
| Vale | Checks the writing style of docs and comments. | `winget install errata-ai.Vale` |
| Pandoc | Builds the documentation site. Needed only for the site. | `winget install JohnMacFarlane.Pandoc` |
| Node.js | Previews and deploys the documentation site. Needed only for the site. | `winget install OpenJS.NodeJS.LTS` |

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
vale --glob='!**/{.terraform,.alzlib}/**' .
terraform-docs -c .terraform-docs.yml <module-folder>
```

## Ship a change

From a feature branch, run:

```powershell
./scripts/ship.ps1 -Message "feat(bootstrap): add identities"
```

The script shows what will ship, and runs `terraform fmt -check`, TFLint, and Vale on the changed files. When the change touches the docs, `site/`, a landing zone, or a workload, it also builds the [documentation site](site/README.md#keep-the-site-in-sync), which fails on broken links and on landing zones missing from the diagrams. It then asks you to type `yes`, and commits, pushes, opens a pull request, and squash-merges it. It finishes on an updated `main` with the feature branch deleted. Run `Get-Help ./scripts/ship.ps1 -Detailed` for all options.

In Claude Code, type `/ship-pr` instead. Claude writes the commit message and the pull request description, and then runs the same script without the prompt.

The script merges without waiting for a review, so review your changes before you run it.

## Remediate existing resources

After a governance apply, run `./platform/30-governance/scripts/policy-remediation.ps1 -WhatIf`, and then the same command without `-WhatIf`. It creates Azure Policy remediation tasks for resources that existed before a policy reached them. See [Run remediation after apply](platform/30-governance/README.md#run-remediation-after-apply).

## Deploy or tear down everything

### Deploy

```powershell
./scripts/deploy-all.ps1
```

The script deploys every layer that has a `terraform.tfvars` file, in dependency order: `10-management`, `20-connectivity`, `30-governance`, landing zones, and then workloads. It asks you to type `yes` one time, and then plans and applies each layer in turn. Terraform can't plan a layer until the layers it looks up exist, so the plans can't all run up front.

State is local for now, so run the script on the machine that has each layer's state files and `terraform.tfvars`. A fresh clone has no state, so Terraform plans to create everything again, and the apply fails on resources that already exist. See [ADR 0002](docs/adr/0002-local-state-first.md).

The deploy adds monthly cost. See each layer's `README.md`. The script stops at the first failure, and at any plan that would destroy or replace a resource, unless you add `-AllowDestroy`. A rerun is safe, because the layers that are already deployed show no changes. On a deployed environment, `-PlanOnly` works as a drift check.

After it applies `30-governance`, the script reminds you to run [remediation](#remediate-existing-resources) about 30 minutes later.

### Tear down

> [!WARNING]
> This destroys every deployed layer, and you can't undo it. Run it with `-PlanOnly` first.

```powershell
./scripts/destroy-all.ps1 -PlanOnly
./scripts/destroy-all.ps1
```

The script finds every layer with state and destroys them in reverse dependency order: workloads, landing zones, `30-governance`, `20-connectivity`, and then `10-management`. It plans every layer first, shows a summary, and asks you to type `yes` one time. It stops at the first failure, and a rerun skips layers that are already empty.

Both scripts leave `bootstrap/` alone unless you add `-IncludeBootstrap`. Resources that policy remediation created aren't in any state file, so check for leftovers in the portal afterward.

## Design decisions

The [architecture decision records](docs/adr/README.md) explain each significant design decision.

## Reference

- [Platform areas](docs/platform-areas.md): where management, governance, and connectivity come from in ALZ, and what each one is responsible for.
- [Management groups](docs/management-groups.md): what each group in the hierarchy is for, and where a subscription belongs.
- [Subscriptions](docs/subscriptions.md): the subscription model for customers, and the subscriptions this project runs in today.
- [Policies](docs/policies.md): the policy assignments on each management group, and how policies work.
- [Terraform commands](docs/terraform-commands.md): a quick reference for running Terraform from your machine.
- [Roadmap](docs/roadmap.md): what's done, and what comes next.
- [Documentation site](site/README.md): how the public site is built from these docs, and how to keep its design consistent.
- [Blog post ideas](docs/blog-ideas.md): ideas for posts that come out of building this landing zone.
