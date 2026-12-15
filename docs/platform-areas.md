# Platform areas

This page explains where the terms *management*, *governance*, and *connectivity* come from, and what each one is responsible for. Use it to decide which layer a new resource or policy belongs in.

## What a landing zone is

A landing zone is the prepared environment that workloads "land" in. It sets up the things every workload needs, once, in a consistent way:

- **Governance:** management groups and Azure Policy, so rules apply automatically.
- **Management:** central logging and monitoring.
- **Connectivity:** a hub network that workload networks (spokes) connect to.
- **Identity:** who can do what, and where.

The full Azure landing zone reference architecture targets large enterprises. The BaseRift Landing Zone Accelerator keeps the same principles with fewer moving parts.

## Where the terms come from

All three terms come from the Azure landing zone (ALZ) guidance in the Cloud Adoption Framework (CAF). ALZ uses them in two ways:

- **Design areas** are topics you have to make decisions about. Governance, Management, and Network topology and connectivity are three of the eight [ALZ design areas](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-areas).
- **Platform subscriptions** are where shared resources live. Management and Connectivity are also subscriptions in the [ALZ conceptual architecture](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/), each under its own management group.

There's no governance subscription. Governance applies across the whole management group hierarchy through Azure Policy and role assignments, so it doesn't live in one subscription.

The layers in this project follow the same split:

| Layer | ALZ area | Deploys to |
|---|---|---|
| `examples/demo/platform/10-management` | Management | The management subscription, in `alz-management` |
| `examples/demo/platform/20-connectivity` | Network topology and connectivity | The connectivity subscription, in `alz-connectivity` |
| `examples/demo/platform/30-governance` | Governance and Resource organization | Management groups under `alz` |

Like full ALZ, this project uses separate management and connectivity subscriptions. See [Subscriptions](subscriptions.md).

## Management

Management covers operations for the platform and its workloads: monitoring, logging, patching, and recovery. Source: [Management design area](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/management).

Typical resources:

- A central Log Analytics workspace, which receives diagnostic settings and activity logs from every subscription.
- Data collection rules for Azure Monitor Agent, such as VM Insights, Change Tracking and Inventory, and Defender for SQL.
- User-assigned managed identities that the Azure Monitor Agent policies use.
- Microsoft Sentinel, when the security team doesn't run it in a separate subscription.
- An Automation account. Older ALZ versions deploy one, and newer versions don't.

Responsibilities:

- Monitor the platform and workloads, with alerts and dashboards.
- Keep operations compliant, for example, with update management through Azure Update Manager.
- Plan business continuity and disaster recovery with Azure Backup and Azure Site Recovery.

## Governance

Governance covers the rules and guardrails that keep every subscription compliant, secure, and cost-controlled. Source: [Governance design area](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/governance).

What it delivers:

- Azure Policy definitions, initiatives, and assignments at management group scope. Examples include allowed regions, required tags, diagnostic settings through `DeployIfNotExists`, denied public IP addresses in `alz-corp`, and Microsoft Defender for Cloud plans.
- Policy exemptions and remediation tasks.
- Role assignments for the managed identities of `DeployIfNotExists` and `Modify` policies. Some of these are on the Log Analytics workspace and the private DNS zones, so `30-governance` runs after `10-management` and `20-connectivity`. See [ADR 0004](adr/0004-governance-last.md).
- Cost controls, such as budgets, tags for chargeback, and restrictions on allowed resource sizes.
- Regulatory compliance tracking through built-in initiatives, such as the Microsoft cloud security benchmark.

The management group hierarchy belongs to a different design area, [Resource organization](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-management-groups). It lives in `30-governance` because you assign policies to management groups, and `Azure/avm-ptn-alz` deploys both together. See [Management groups](management-groups.md) and [Policies](policies.md).

## Connectivity

Connectivity covers network topology, hybrid connectivity, Domain Name System (DNS), and traffic inspection. Source: [Network topology and connectivity design area](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/network-topology-and-connectivity).

Typical resources:

- A hub virtual network, or Azure Virtual WAN, in each region.
- Azure Firewall or a third-party network virtual appliance to inspect traffic.
- VPN Gateway and ExpressRoute gateways for on-premises connectivity.
- Azure Bastion for secure access to virtual machines.
- Azure DDoS Protection.
- Private DNS zones for Azure Private Link, linked to the hub.
- Azure DNS Private Resolver for hybrid name resolution.
- Route tables and the IP address plan.

Responsibilities:

- Peer landing zone virtual networks to the hub, together with subscription vending.
- Control traffic that enters and leaves the platform. Workload-specific ingress, such as Application Gateway with a web application firewall, usually stays in the workload's landing zone. This project shares one gateway in the hub instead, because a small company pays its fixed price only once. See [ADR 0018](adr/0018-shared-ingress-in-the-hub.md).

Azure Firewall, Azure DDoS Protection, VPN and ExpressRoute gateways, and Azure Bastion are expensive. In this project, each one sits behind a feature flag that defaults to `false`.

## Design area coverage

CAF defines eight [design areas](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-areas) for Azure landing zones. The three platform layers cover four of them. Three more are partly covered, and one isn't covered yet:

| Design area | Coverage | Where | Next |
|---|---|---|---|
| Management | Covered | `10-management` | Alerts and an action group, and backup |
| Network topology and connectivity | Covered | `20-connectivity` | Config-driven vending, and multi-region |
| Governance | Covered | `30-governance` | Nothing planned |
| Resource organization | Covered | `30-governance` | Config-driven vending |
| Identity and access management | Partial | `bootstrap` creates the pipeline identities. `alz-identity` has no subscription. | A role model for Microsoft Entra groups |
| Security | Partial | `30-governance` configures Microsoft Defender for Cloud through policy. `alz-security` has no subscription. | Microsoft Sentinel, when a customer needs it |
| Platform automation and DevOps | Partial | The Terraform layers, `bootstrap`, remote state, CI checks, and four manual deployment workflows | A second reviewer before apply |
| Azure billing and Microsoft Entra tenants | Not covered | Nothing yet | The billing scope that subscription vending uses |

The layer numbers leave gaps, so a new area can become its own layer, such as `15-identity`, without renaming anything.

Full ALZ also has two more platform subscriptions:

- **Identity:** for domain controllers or Microsoft Entra Domain Services. This project creates the `alz-identity` group, but no subscription.
- **Security:** newer ALZ versions add a separate subscription for Microsoft Sentinel and other security tools. This project creates the `alz-security` group, but no subscription.

Add an identity or security subscription when a customer needs it. See [ADR 0005](adr/0005-separate-platform-subscriptions.md).

## Who owns what

In CAF, a central platform team owns management, governance, and connectivity. Application teams own the workload landing zones. Those landing zones use what the platform provides: their logs go to the management workspace, governance policies apply to them, and their traffic flows through the connectivity hub.
