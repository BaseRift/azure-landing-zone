# Subscriptions

This page explains how the landing zone uses subscriptions: the recommended model for customers, and the subscriptions this project runs in today. Use it as a quick reference when someone asks how many subscriptions they need, or where a workload should go.

A subscription is a boundary for access, policy, quotas, and billing. Subscriptions are free, so the question is how much separation you need, not cost.

For the groups that subscriptions sit in, see [Management groups](management-groups.md).

## Current setup: Two platform subscriptions

This project runs the platform in **two subscriptions**, one for each platform area it deploys. See [ADR 0005](adr/0005-separate-platform-subscriptions.md).

```
Tenant Root Group
└── alz
    ├── alz-platform
    │   ├── alz-management    ← management: bootstrap and 10-management
    │   ├── alz-connectivity  ← connectivity: 20-connectivity
    │   ├── alz-identity      (empty)
    │   └── alz-security      (empty)
    ├── alz-landingzones
    │   ├── alz-corp          ← corp: examples/demo/landing-zones/corp-example
    │   └── alz-online        (empty)
    ├── alz-sandbox           (empty)
    └── alz-decommissioned    (empty)
```

What this means:

- **Each layer deploys to the subscription for its area.** `bootstrap` and `10-management` use the management subscription. `20-connectivity` uses the connectivity subscription.
- **`30-governance` places every subscription.** That includes the platform subscriptions and each landing zone subscription in `landing_zone_subscriptions`, so exactly one Terraform state owns each placement. See [ADR 0008](adr/0008-landing-zones-before-vending.md).
- **Workload policies don't reach anything yet.** A subscription can sit in only one management group, so the policies on `alz-corp`, `alz-online`, and `alz-sandbox` apply only after a workload subscription moves there.

## Recommended model for customers

| Subscription | Management group | Holds | How many |
|---|---|---|---|
| Management | `alz-management` | Log Analytics and the pipeline identities. | Exactly one |
| Connectivity | `alz-connectivity` | The hub network, private Domain Name System (DNS) zones, and the optional firewall. | Exactly one |
| Workload, production | `alz-corp` or `alz-online` | Production resources for one workload. | One per workload |
| Workload, nonproduction | `alz-corp` or `alz-online` | Dev and test resources for the same workload. | One per workload, recommended |
| Sandbox | `alz-sandbox` | Experiments. | Optional |

A small company starts with **three or four subscriptions**: two platform subscriptions, plus one or two for its first workload. It adds more as it adds workloads.

## Why the model looks like this

### Two platform subscriptions, not four

<!-- vale Microsoft.Contractions = NO -->
CAF says: "Do not combine platform responsibilities into a single subscription."
<!-- vale Microsoft.Contractions = YES -->
Full ALZ has four platform areas: management, connectivity, identity, and security. This project builds all four management groups, but creates subscriptions only for the two it uses. A small company doesn't run domain controllers or Microsoft Sentinel on day one, so identity and security subscriptions would stay empty. Add them when a customer needs them.

### Separate production from nonproduction

CAF recommends this split. Separate subscriptions keep a dev mistake, or a dev admin, away from production, and they give each environment its own quotas and cost reports.

### One workload per subscription where you can

Billing per workload stays clear, and each workload has its own quotas and access. A small customer can share one subscription between a few small workloads by using resource groups, but that's a compromise, not the goal.

## How the Terraform supports growth

Each layer takes the ID of the subscription it deploys to, such as `management_subscription_id`, from `examples/demo/shared.tfvars`, or from its own `terraform.tfvars` for a landing zone or workload subscription. The IDs never appear in code.

To add an identity or security subscription, follow these steps:

1. Create the new subscription.
2. Add its placement to `subscription_placement` in `modules/governance/locals.tf`. The `alz-identity` and `alz-security` groups already exist. This is a change to a module, so in a clone, keep it small, and upgrades merge with few conflicts. An instance repository that references a release can't make it. See [ADR 0019](adr/0019-versioned-modules-and-demo-example.md).
3. Apply `30-governance`.

To add a workload subscription, follow these steps:

1. Create the new subscription.
2. Add it to `landing_zone_subscriptions` in `examples/demo/platform/30-governance/terraform.tfvars`, with the group `corp`, `online`, or `sandbox`.
3. Apply `30-governance`.
4. Copy `examples/demo/landing-zones/corp-example` to a new folder, and apply it.

Subscription vending will replace steps 2 to 4 later.

> [!WARNING]
> Changing the subscription ID on a layer that's already deployed makes Terraform plan to destroy the resources in the old subscription and create them in the new one. Review the plan, and move or re-create resources on purpose.

## How this differs from full ALZ

| Full ALZ | This project | Why |
|---|---|---|
| Four platform subscriptions: management, connectivity, identity, and security | Four platform groups, but subscriptions for management and connectivity only | A small company doesn't need identity or security subscriptions on day one. |
| Many workload subscriptions from day one | Start with three or four subscriptions, and grow | Customers add subscriptions as they add workloads. |

The subscription counts are this project's own recommendation, not official guidance. The principles behind them, separating environments and treating a subscription as a unit of management, come from the CAF guidance in the next section.

## Learn more

- [Subscription considerations and recommendations](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-subscriptions) on Microsoft Learn
- [Management groups](management-groups.md) in this repository
