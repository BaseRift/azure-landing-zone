# Management groups

This page explains what each management group in the hierarchy is for. Use it as a quick reference when you decide where a subscription belongs, or when someone asks why a group exists.

`examples/demo/platform/30-governance` builds this hierarchy.

## The hierarchy

```
Tenant Root Group
└── alz                      intermediate root, main policy scope
    ├── alz-platform         parent for platform subscriptions
    │   ├── alz-management   Log Analytics and the pipeline identities
    │   ├── alz-connectivity the hub network and private DNS zones
    │   ├── alz-identity     domain controllers (empty)
    │   └── alz-security     Microsoft Sentinel (empty)
    ├── alz-landingzones     parent for all workloads
    │   ├── alz-corp         private workloads, connected to the hub
    │   └── alz-online       internet-facing workloads
    ├── alz-sandbox          experiments, isolated from the hub
    └── alz-decommissioned   retired subscriptions, frozen before you cancel them
```

Policies and role assignments flow down. A subscription inherits everything assigned to its group and to every group above it.

## Quick reference

| Group | Put a subscription here when… | Typical policies |
|---|---|---|
| `alz` | Never. Subscriptions go into a child group. | Allowed regions, security baseline audit, Microsoft Defender for Cloud settings, and diagnostics to the central Log Analytics workspace. |
| `alz-platform` | Never. Subscriptions go into one of its four child groups. | Key Vault guardrails, and an audit of subnets with default outbound internet access. |
| `alz-management` | It runs monitoring and the pipeline identities. | No extra assignments. Policies from `alz` and `alz-platform` still apply. |
| `alz-connectivity` | It runs the hub network and shared DNS. | No extra assignments. Policies from `alz` and `alz-platform` still apply. |
| `alz-identity` | It runs domain controllers or Microsoft Entra Domain Services. | No RDP or SSH from the internet, no public IP addresses, and a network security group on every subnet. |
| `alz-security` | It runs Microsoft Sentinel or other security tools. | No extra assignments. Policies from `alz` and `alz-platform` still apply. |
| `alz-landingzones` | Never. Subscriptions go into `alz-corp` or `alz-online`. | No RDP or SSH from the internet, a network security group on every subnet, HTTPS for storage, and TLS 1.2 or later. |
| `alz-corp` | People reach the workload only through the internal network. | Deny public network access on PaaS services and public IP addresses on network interfaces. |
| `alz-online` | The public reaches the workload directly from the internet. | No extra assignments. Policies from `alz` and `alz-landingzones` still apply. |
| `alz-sandbox` | Someone wants to experiment. | Block network connections to the rest of the environment. |
| `alz-decommissioned` | You're retiring the workload. | Deny new resources, and shut down VMs. |

## Purpose of each group

### `alz`: The intermediate root

This group is the top of everything the landing zone manages. It holds the policies that apply to every subscription, such as allowed regions, the security baseline audit, and diagnostics to the central Log Analytics workspace.

It sits below the tenant root group so that you can test and change governance without touching the whole tenant. Microsoft advises against assigning policy directly at the tenant root group.

### `alz-platform`: The parent for platform subscriptions

<!-- vale Microsoft.Contractions = NO -->
<!-- The CAF quote stays word for word. -->
You don't place subscriptions directly in this group. It holds the policies that apply to every platform area, and its child groups hold one subscription each. CAF says: "Do not combine platform responsibilities into a single subscription." See [ADR 0005](adr/0005-separate-platform-subscriptions.md).
<!-- vale Microsoft.Contractions = YES -->

### `alz-management`: Monitoring and operations

This group holds the management subscription. It runs the central Log Analytics workspace that every subscription sends logs to, and the pipeline identities from [`bootstrap`](../examples/demo/bootstrap/README.md).

### `alz-connectivity`: The hub network

This group holds the connectivity subscription. It runs the hub virtual network, the private Domain Name System (DNS) zones, and the optional firewall, all from `20-connectivity`.

Full ALZ assigns Azure DDoS Network Protection here. This project leaves it out because of its cost. See [Policies](policies.md).

### `alz-identity`: Domain controllers

This group is for an identity subscription that runs Windows Server Active Directory domain controllers or Microsoft Entra Domain Services. It's empty until a customer needs one. Its policies block RDP and SSH from the internet, deny public IP addresses, and require a network security group on every subnet.

### `alz-security`: Security tools

This group is for a security subscription that runs Microsoft Sentinel and other security tools. It's empty until a customer needs one. Like full ALZ, it has no extra policies.

### `alz-landingzones`: The parent for workloads

You don't place subscriptions directly in this group. It holds policies that apply to every workload but not to the platform, such as blocking RDP and SSH from the internet, requiring a network security group on every subnet, and requiring HTTPS for storage accounts.

Its two child groups add the rules that differ between private and public workloads.

### `alz-corp`: Private workloads

This group is for workloads that people reach only through the internal network, such as internal apps and line-of-business systems.

Policies here are the strictest on networking. They deny public network access on platform as a service (PaaS) services, so workloads reach them through private endpoints. They also deny public IP addresses on network interfaces, and they block VPN and ExpressRoute gateways, because connectivity belongs in the hub. No policy creates or checks the peering to the hub. Each landing zone sets it up, for example, `examples/demo/landing-zones/corp-example`.

### `alz-online`: Internet-facing workloads

This group is for workloads that the public reaches directly, such as websites and public APIs. Policies here allow public endpoints, but the security baseline from `alz` still applies.

Keeping these workloads separate means you don't weaken the corp rules to make one public app work.

### `alz-sandbox`: Experiments

This group is for subscriptions where developers try things out. It has light policies so people can explore. Its one assignment blocks virtual network peering and gateways, so a sandbox can't connect to the hub network, and a mistake can't reach production.

The code doesn't create budgets yet. Consider adding them to sandbox subscriptions to limit cost.

### `alz-decommissioned`: Subscriptions on their way out

When you retire a workload, move its subscription here before you cancel it. Policies here deny new resources, which keeps the subscription frozen while you confirm that nothing still depends on it.

> [!CAUTION]
> The policy here also shuts down VMs. Move a subscription here only when its workload can stop.

## Subscription lifecycle

The hierarchy mirrors a subscription's life:

1. Start in `alz-sandbox` to experiment.
2. Move to `alz-corp` or `alz-online` for production.
3. Move to `alz-decommissioned` when you retire the workload, and cancel the subscription later.

Moving a subscription between groups is quick, and its inherited policies change right away.

## How this differs from full ALZ

| Full ALZ | This project | Why |
|---|---|---|
| A `local` group under `landingzones`, for Azure Local disconnected operations | No `local` group | Few small companies run Azure Local disconnected operations. |
| 122 policy assignments in the groups this project uses | 34 hand-picked assignments | Fewer assignments are easier to understand, test, and explain to a customer. |

The platform groups match full ALZ. Leaving out `local` is this project's own choice, not official guidance. You can add it later if a customer needs it.

## Learn more

- [Management groups design area](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-management-groups) on Microsoft Learn
- [What are Azure management groups?](https://learn.microsoft.com/azure/governance/management-groups/overview)
- [Subscriptions](subscriptions.md) in this repository
- [Policies](policies.md) in this repository
