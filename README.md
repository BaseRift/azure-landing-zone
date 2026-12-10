# BaseRift

BaseRift is a right-sized Azure landing zone built with Terraform. It follows Microsoft's [Cloud Adoption Framework (CAF)](https://learn.microsoft.com/azure/cloud-adoption-framework/) and [Azure landing zone](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/) guidance, and its modules wrap [Azure Verified Modules (AVM)](https://azure.github.io/Azure-Verified-Modules/).

It's built for small businesses and designed to grow with them into medium-sized ones. The defaults fit a small company, and feature flags let you turn on more as you grow, such as Azure Firewall, VPN gateways, or more policies.

> [!NOTE]
> **Status:** work in progress. Every layer passes `terraform validate`, TFLint, and its tests. There's no pipeline yet, state is local, and the whole platform hasn't been deployed end to end yet. See the [roadmap](docs/roadmap.md) and the [known gaps](docs/security-baseline.md#known-gaps).

## At a glance

- **Cost:** about USD 19 a month for the platform with its defaults, plus log ingestion and DNS queries. Azure Firewall, VPN, Bastion, and DNS Private Resolver are each behind a flag that's off by default. See [What it costs](#what-it-costs).
- **Governance:** 11 management groups and 34 ALZ policy assignments, trimmed from 122 in full ALZ. See [Policies](docs/policies.md).
- **Decisions:** every significant choice has an [architecture decision record](docs/adr/README.md).

```mermaid
flowchart LR
  subgraph gov["30-governance: management groups and policy"]
    direction TB
    alz["alz"] --> plat["alz-platform"] & lzs["alz-landingzones"]
    lzs --> corp["alz-corp"]
  end
  subgraph mgmt["10-management"]
    law["Log Analytics workspace"]
  end
  subgraph conn["20-connectivity"]
    hub["Hub virtual network"] --- dns["Private DNS zones"]
    hub -. optional .- fw["Azure Firewall"]
    hub -. optional .- agw["Application Gateway"]
  end
  subgraph lz["landing-zones/corp-example"]
    spoke["Spoke virtual network"] --- wl["workloads/corp-example-vm"]
  end
  spoke <-->|peering| hub
  agw -. "publishes private apps" .-> wl
  gov -. "policy sends logs" .-> law
  gov -. "policy registers private endpoints" .-> dns
```

### What it costs

Rough monthly list prices in USD, in Poland Central. Each layer's `README.md` has the details.

| Component | Flag | Default | Monthly cost |
|---|---|---|---|
| Private DNS zones, about 90 | `enable_private_dns_zones` | On | USD 19, plus queries |
| Log Analytics workspace | None | On | Pay per GB ingested |
| VM monitoring | `enable_vm_monitoring` | On | USD 0, plus ingestion for each VM |
| Azure Firewall Basic | `enable_firewall` | Off | USD 288, plus data and two public IPs |
| VPN gateway, VpnGw1AZ | `enable_vpn_gateway` | Off | USD 157, with its public IP |
| Application Gateway Standard_v2 | `enable_application_gateway` | Off | USD 150, with its public IP, plus capacity units. WAF_v2: USD 380. |
| Azure Bastion Basic | `enable_bastion` | Off | USD 139, plus a public IP |
| DNS Private Resolver | `enable_private_dns_resolver` | Off | USD 180 |
| DDoS Network Protection | `enable_ddos_protection` | Off | About USD 3,000 |

### What you need

- A Microsoft Entra ID tenant, and permission to create management groups, policy assignments, and role assignments under the tenant root group. Owner on the tenant root group covers all three. See [`30-governance`](examples/demo/platform/30-governance/README.md).
- At least three subscriptions: management, connectivity, and one for each landing zone. See [Subscriptions](docs/subscriptions.md).
- Owner on each subscription, for the person or pipeline that deploys.
- Terraform 1.11 or later and the Azure CLI. See [Get started](#get-started).

### How this was built

The rules in [`CLAUDE.md`](CLAUDE.md) shape every change: exact version pins, a price check before each resource, and an ADR for each significant choice. Every change ships through a pull request, with its checks in `scripts/ship.ps1`.

## About landing zones

A landing zone is the prepared environment that workloads "land" in. It sets up the things every workload needs, once, in a consistent way:

- **Governance:** management groups and Azure Policy, so rules apply automatically.
- **Management:** central logging and monitoring.
- **Connectivity:** a hub network that workload networks (spokes) connect to.
- **Identity:** who can do what, and where.

The full Azure landing zone reference architecture targets large enterprises. This project keeps the same principles with fewer moving parts.

## Layers

The demo deployment in [`examples/demo/`](examples/demo/platform/README.md) has one root module for each layer, each with its own state. Deploy them in order, because later layers read values from earlier ones.

The three platform layers cover four of the eight ALZ design areas. See [Design area coverage](docs/platform-areas.md#design-area-coverage) for the other four, and what's planned.

| Layer | Purpose |
|---|---|
| [`bootstrap`](examples/demo/bootstrap/) | Pipeline identities, and optional state storage. |
| [`platform/10-management`](examples/demo/platform/10-management/) | Log Analytics workspace, and the data collection rule and identity that VM monitoring uses. |
| [`platform/20-connectivity`](examples/demo/platform/20-connectivity/) | Hub virtual network, private Domain Name System (DNS) zones, and optional firewall, Bastion, gateways, and Application Gateway. |
| [`platform/30-governance`](examples/demo/platform/30-governance/) | Management group hierarchy, ALZ policies, and every subscription placement. Needs `10-management` and `20-connectivity`. |
| [`landing-zones/corp-example`](examples/demo/landing-zones/corp-example/) | Example corp landing zone: a spoke network peered to the hub, built with [`modules/subscription-vending`](modules/subscription-vending/). Needs `30-governance` to place its subscription first. |
| [`workloads/corp-example-vm`](examples/demo/workloads/corp-example-vm/) | Example workload: a small Windows VM in the corp spoke. Needs `landing-zones/corp-example`. |

## Repository layout

| Folder | What's in it |
|---|---|
| `modules/` | The product: the modules that every deployment calls, such as wrappers over AVM. |
| `examples/demo/bootstrap/` | Pipeline identities and optional state storage, with plain `azurerm` resources and local state. |
| `examples/demo/platform/` | The platform layers: root modules with one state each (`10-`, `20-`, `30-`). |
| `examples/demo/landing-zones/` | One root module per landing zone, each a call to `modules/subscription-vending`. See [ADR 0012](docs/adr/0012-spoke-module.md). |
| `examples/demo/workloads/` | The sample workload, a root module that deploys into a landing zone. |
| `docs/` | Reference pages for management groups, subscriptions, and policies, and the [architecture decision records](docs/adr/README.md). |
| `scripts/` | Scripts that deploy, tear down, and ship changes. |
| `.github/` | Contribution guidelines, the security policy, and issue and pull request templates. |

`bootstrap/` and each folder under `platform/`, `landing-zones/`, and `workloads/` in `examples/demo/` is a root module that you deploy, with its own state. You never deploy the folders in `modules/` directly. Your own deployment copies these roots and tailors them, and leaves `modules/` as it is. See [Use BaseRift for a deployment](docs/use-baserift.md), and [Platform layers](examples/demo/platform/README.md).

Releases are git tags, such as `v0.1.0`. The [changelog](CHANGELOG.md) lists what each one changes.

## Get started

You need [Terraform](https://developer.hashicorp.com/terraform/install) 1.11 or later and the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli). On Windows:

```powershell
winget install Hashicorp.Terraform
winget install Microsoft.AzureCLI
```

1. Sign in to your tenant, and select the subscription:

   ```bash
   az login --tenant <tenant-id-or-domain>
   az account set --subscription <subscription-id>
   ```

2. Deploy [`bootstrap`](examples/demo/bootstrap/README.md). It keeps its own local state, and the deploy script below leaves it alone.
3. In each layer that you want, copy `terraform.tfvars.example` to `terraform.tfvars`, and fill in your values.
4. [Deploy the layers](#deploy) in order.

## Deploy or tear down everything

### Deploy

```powershell
./scripts/deploy-all.ps1
```

The script deploys every layer that has a `terraform.tfvars` file, in dependency order: `10-management`, `20-connectivity`, `30-governance`, landing zones, and then workloads. It asks you to type `yes` one time, and then plans and applies each layer in turn. Terraform can't plan a layer until the layers it looks up exist, so the plans can't all run up front.

State is local for now, so run the script on the machine that has each layer's state files and `terraform.tfvars`. A fresh clone has no state, so Terraform plans to create everything again, and the apply fails on resources that already exist. See [ADR 0002](docs/adr/0002-local-state-first.md).

The deploy adds monthly cost. See each layer's `README.md`. The script stops at the first failure, and at any plan that would destroy or replace a resource, unless you add `-AllowDestroy`. A rerun is safe, because the layers that are already deployed show no changes. On a deployed environment, `-PlanOnly` works as a drift check.

After it applies `30-governance`, the script reminds you to run [remediation](#remediate-existing-resources) about 30 minutes later.

### Remediate existing resources

After a governance apply, run `./examples/demo/platform/30-governance/scripts/policy-remediation.ps1 -WhatIf`, and then the same command without `-WhatIf`. It creates Azure Policy remediation tasks for resources that existed before a policy reached them. See [Run remediation after apply](examples/demo/platform/30-governance/README.md#run-remediation-after-apply).

### Tear down

> [!WARNING]
> This destroys every deployed layer, and you can't undo it. Run it with `-PlanOnly` first.

```powershell
./scripts/destroy-all.ps1 -PlanOnly
./scripts/destroy-all.ps1
```

The script finds every layer with state and destroys them in reverse dependency order: workloads, landing zones, `30-governance`, `20-connectivity`, and then `10-management`. It plans every layer first, shows a summary, and asks you to type `yes` one time. It stops at the first failure, and a rerun skips layers that are already empty.

Both scripts leave `examples/demo/bootstrap/` alone unless you add `-IncludeBootstrap`. Resources that policy remediation created aren't in any state file, so check for leftovers in the portal afterward.

## Learn more

- [Architecture decision records](docs/adr/README.md): why BaseRift is built the way it is.
- [Platform areas](docs/platform-areas.md), [Management groups](docs/management-groups.md), [Subscriptions](docs/subscriptions.md), and [Policies](docs/policies.md): how the landing zone is organized.
- [Terraform commands](docs/terraform-commands.md): a quick reference for running one layer from your machine.
- [Roadmap](docs/roadmap.md): what's done, and what comes next.
- [Security baseline and known gaps](docs/security-baseline.md): what BaseRift secures, and what it leaves out.

## Contributing

This repository doesn't accept outside contributions yet. You're welcome to open an issue for a bug or a question, and to fork the code under its license. See [Contributing](.github/CONTRIBUTING.md). To report a vulnerability, follow the [security policy](.github/SECURITY.md), and don't open a public issue.

## License

BaseRift is available under the [MIT License](LICENSE).

## Maintain this repository

These sections are for the maintainers.

### Tools

Besides Terraform and the Azure CLI, you need these tools. On Windows, install each one with `winget install <ID>`.

| Tool | Purpose | winget ID |
|---|---|---|
| TFLint | Finds Terraform mistakes that `validate` misses. | `TerraformLinters.tflint` |
| terraform-docs | Generates the inputs and outputs tables in each README. | `Terraform-docs.Terraform-docs` |
| Vale | Checks the writing style of docs and comments. | `errata-ai.Vale` |

Then download the linter plugins and styles, once per clone:

```bash
tflint --init
vale sync
```

### Checks

Run these commands from the repository root before each commit:

```bash
terraform fmt -recursive
tflint --recursive
vale --glob='!**/{.terraform,.alzlib}/**' .
terraform-docs -c .terraform-docs.yml <module-folder>
```

### Ship a change

From a feature branch, run:

```powershell
./scripts/ship.ps1 -Message "feat(bootstrap): add identities"
```

The script shows what will ship, and runs `terraform fmt -check`, TFLint, and Vale on the changed files. It runs `terraform test` in each changed module that has tests, and `scripts/check-policy-docs.py` when the governance archetypes or [Policies](docs/policies.md) change. It then asks you to type `yes`, and commits, pushes, opens a pull request, and squash-merges it. It finishes on an updated `main` with the feature branch deleted. Run `Get-Help ./scripts/ship.ps1 -Detailed` for all options.

In Claude Code, type `/ship-pr` instead. Claude writes the commit message and the pull request description, and then runs the same script without the prompt.

The script merges without waiting for a review, so review your changes before you run it.
