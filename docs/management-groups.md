# Management groups

This page explains what each management group in the hierarchy is for. Use it as a quick reference when you decide where a subscription belongs, or when someone asks why a group exists.

`platform/20-governance` builds this hierarchy.

## The hierarchy

```
Tenant Root Group
└── alz                      intermediate root, main policy scope
    ├── alz-platform         shared platform services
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
| `alz` | Never. Subscriptions go into a child group. | Allowed regions, required tags, security baseline, diagnostics to the central Log Analytics workspace. |
| `alz-platform` | It runs shared services for all workloads. | Protect shared resources, such as the hub network and Log Analytics. |
| `alz-landingzones` | Never. Subscriptions go into `alz-corp` or `alz-online`. | Rules for every workload, but not for the platform. |
| `alz-corp` | People reach the workload only through the internal network. | Deny public IP addresses, require private endpoints for PaaS services. |
| `alz-online` | The public reaches the workload directly from the internet. | Allow public endpoints. The security baseline from `alz` still applies. |
| `alz-sandbox` | Someone wants to experiment. | Light policies, no hub connection, budgets. |
| `alz-decommissioned` | You're retiring the workload. | Deny new resources. |

## Purpose of each group

### `alz`: The intermediate root

This group is the top of everything the landing zone manages. It holds the policies that apply to every subscription, such as allowed regions, required tags, the security baseline, and diagnostics to the central Log Analytics workspace.

It sits below the tenant root group so that you can test and change governance without touching the whole tenant. Microsoft advises against assigning policy directly at the tenant root group.

### `alz-platform`: Shared platform services

This group holds the subscriptions that run shared services for all workloads, such as the hub network, private Domain Name System (DNS) zones, Log Analytics, and the pipeline identities.

Full ALZ splits these services into separate identity, management, and connectivity groups. Small companies seldom need that split, so one group keeps things simple.

### `alz-landingzones`: The parent for workloads

You don't place subscriptions directly in this group. It holds policies that apply to every workload but not to the platform, such as requiring diagnostics on app resources or blocking certain resource types.

Its two child groups add the rules that differ between private and public workloads.

### `alz-corp`: Private workloads

This group is for workloads that people reach only through the internal network, such as internal apps and line-of-business systems.

Policies here are the strictest on networking. They deny public IP addresses, require private endpoints for platform as a service (PaaS) services, and expect a peering to the hub network.

### `alz-online`: Internet-facing workloads

This group is for workloads that the public reaches directly, such as websites and public APIs. Policies here allow public endpoints, but the security baseline from `alz` still applies.

Keeping these workloads separate means you don't weaken the corp rules to make one public app work.

### `alz-sandbox`: Experiments

This group is for subscriptions where developers try things out. It has light policies so people can explore, but it doesn't connect to the hub network, so a mistake can't reach production.

Add budgets here to limit cost.

### `alz-decommissioned`: Subscriptions on their way out

When you retire a workload, move its subscription here before you cancel it. Policies here deny new resources, which keeps the subscription frozen while you confirm that nothing still depends on it.

## Subscription lifecycle

The hierarchy mirrors a subscription's life:

1. Start in `alz-sandbox` to experiment.
2. Move to `alz-corp` or `alz-online` for production.
3. Move to `alz-decommissioned` when you retire the workload, and cancel the subscription later.

Moving a subscription between groups is quick, and its inherited policies change right away.

## How this differs from full ALZ

| Full ALZ | This project | Why |
|---|---|---|
| Separate `identity`, `management`, and `connectivity` groups under `platform` | One `alz-platform` group | Small companies usually run all platform services in one or two subscriptions. |
| Default library with around 100 policy assignments | A short, hand-picked policy list | Fewer assignments are easier to understand, test, and explain to a customer. |

You can add the extra groups later if a customer grows into them. Microsoft's guidance on [tailoring the Azure landing zone architecture](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/tailoring-alz) supports adapting the hierarchy to your requirements.

## Learn more

- [Management groups design area](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-management-groups) on Microsoft Learn
- [What are Azure management groups?](https://learn.microsoft.com/azure/governance/management-groups/overview)
- [Subscriptions](subscriptions.md) in this repository
- [Policies](policies.md) in this repository
