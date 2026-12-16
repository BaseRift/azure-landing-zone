# BaseRift Landing Zone Accelerator

**The Azure landing zone design that Microsoft builds for enterprises, right-sized for small and growing companies. Built with Terraform on Azure Verified Modules.**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![Release](https://img.shields.io/github/v/tag/BaseRift/azure-landing-zone?label=release)](CHANGELOG.md)
[![Terraform](https://img.shields.io/badge/terraform-%E2%89%A5%201.11-7B42BC)](https://developer.hashicorp.com/terraform/install)

The BaseRift Landing Zone Accelerator gives a small or growing company the foundation that Microsoft's guidance describes for enterprises: governance, central logging, and a secure hub network, without the enterprise bill or complexity. It's an independent accelerator for Microsoft Azure that follows Microsoft's [Cloud Adoption Framework (CAF)](https://learn.microsoft.com/azure/cloud-adoption-framework/) and [Azure landing zone](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/) guidance.

## Why BaseRift Landing Zone

- **Starts at about USD 19 a month.** Every expensive feature, such as Azure Firewall or a VPN gateway, is behind a flag that's off by default. See [What it costs](#what-it-costs).
- **Enterprise patterns, right-sized.** The full Azure landing zone design, trimmed to what you need on day one: 11 management groups, and 34 policy assignments instead of 122. See [Policies](docs/policies.md).
- **Built on Azure Verified Modules.** Microsoft's [Azure Verified Modules (AVM)](https://azure.github.io/Azure-Verified-Modules/) do the heavy lifting, pinned to exact versions, so upgrades happen when you choose.
- **Grows with you.** A firewall, VPN access, Bastion, and more landing zones are each one setting away, so you add them when the business needs them.
- **Every decision explained.** Each significant choice has an [architecture decision record](docs/adr/README.md), so you can see why it's built this way, and change it with confidence.

## What you get

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.svg">
  <img src="docs/images/architecture-light.svg" alt="The alz management group applies policy to the platform and landing zone branches. The platform holds the Log Analytics workspace, and a hub virtual network with private DNS zones and optional features. The corp landing zone holds a spoke virtual network, peered to the hub, with a sample VM.">
</picture>

Each layer is a root module with its own state, and each one calls a module from `modules/`. Deploy them in this order:

| Layer | What it builds | Module |
|---|---|---|
| [`bootstrap`](examples/demo/bootstrap/) | Pipeline identities, and optional state storage | [`bootstrap`](modules/bootstrap/) |
| [`10-management`](examples/demo/platform/10-management/) | Log Analytics workspace, and VM monitoring | [`management`](modules/management/) |
| [`20-connectivity`](examples/demo/platform/20-connectivity/) | Hub network, private DNS zones, and optional firewall, gateways, Bastion, and Application Gateway | [`connectivity`](modules/connectivity/) |
| [`30-governance`](examples/demo/platform/30-governance/) | Management groups, ALZ policies, and subscription placements | [`governance`](modules/governance/) |
| [`corp-example`](examples/demo/landing-zones/corp-example/) | A landing zone: a spoke network peered to the hub | [`subscription-vending`](modules/subscription-vending/), and [`hub-lookup`](modules/hub-lookup/) to follow the hub's features |
| [`corp-example-vm`](examples/demo/workloads/corp-example-vm/) | A sample Windows VM in the landing zone | [`naming`](modules/naming/), and the AVM virtual machine module |

## What it costs

Rough monthly list prices in USD, in Poland Central. Each module's `README.md` has the details.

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
| ExpressRoute gateway, ErGw1AZ | `enable_expressroute_gateway` | Off | A few hundred USD, plus the ExpressRoute circuit |
| DDoS Network Protection | `enable_ddos_protection` | Off | About USD 3,000 |

The sample workload, [`corp-example-vm`](examples/demo/workloads/corp-example-vm/README.md#cost), adds about USD 140 a month while its VM runs all month.

## Quick start

You need a Microsoft Entra ID tenant, Owner on its tenant root group, three subscriptions, Terraform 1.11 or later, and the Azure CLI. [Deploy the demo](docs/deploy.md) has the details.

1. Sign in: `az login --tenant <tenant-id-or-domain>`.
2. Deploy [`bootstrap`](examples/demo/bootstrap/README.md) once.
3. Copy `examples/demo/shared.tfvars.example` to `shared.tfvars`, and set the tenant and subscription IDs. Then, in each layer under `examples/demo/`, copy `terraform.tfvars.example` to `terraform.tfvars`, and fill in its own values.
4. Deploy every layer in order:

   ```powershell
   ./scripts/deploy-all.ps1
   ```

## Use it for your company

Clone the accelerator and tailor it, or keep your own repository that references a release by its tag. Either way, you change the roots and the config, and leave `modules/` unchanged, so upgrades stay simple. See [Use BaseRift for a deployment](docs/use-baserift.md).

## Documentation

- [Deploy the demo](docs/deploy.md): deploy, remediate, and tear down every layer.
- [Terraform commands](docs/terraform-commands.md): run one layer at a time.
- [Platform areas](docs/platform-areas.md), [Management groups](docs/management-groups.md), [Subscriptions](docs/subscriptions.md), and [Policies](docs/policies.md): how the landing zone is organized.
- [Security baseline and known gaps](docs/security-baseline.md): what the accelerator secures, and what it leaves out.
- [Architecture decision records](docs/adr/README.md): why it's built the way it is.
- [Changelog](CHANGELOG.md) and [roadmap](docs/roadmap.md): what changed in each release, and what comes next.

## Status

Work in progress. Every layer, from the platform to the sample landing zone and workload, deploys end to end in a test tenant, and every module except `governance` has offline tests. Every layer except bootstrap keeps its state in an Azure Storage account. See the [roadmap](docs/roadmap.md) and the [known gaps](docs/security-baseline.md#known-gaps).

## Built with Claude Code

The maintainer builds the accelerator with AI assistance, working with [Claude Code](https://code.claude.com/docs), an AI coding assistant, to write the Terraform, the tests, the scripts, and the docs. A person reviews every change before it merges, and every layer deploys end to end in a test tenant.

The assistant follows the rules in [`CLAUDE.md`](CLAUDE.md): exact version pins, a price check before each resource, secure defaults, an ADR for each significant choice, and no `terraform apply` until a person says yes. You can reuse those rules when you tailor the accelerator, with or without an AI assistant. See [ADR 0028](docs/adr/0028-publish-the-ai-instructions.md).

## Contributing

This repository doesn't accept outside contributions yet. You're welcome to open an issue for a bug or a question, and to fork the code under its license. See [Contributing](.github/CONTRIBUTING.md). To report a vulnerability, use [GitHub private vulnerability reporting](https://github.com/BaseRift/azure-landing-zone/security/advisories/new), and don't open a public issue.

## License

The BaseRift Landing Zone Accelerator is available under the [MIT License](LICENSE).
