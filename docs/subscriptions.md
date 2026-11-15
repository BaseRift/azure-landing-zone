# Subscriptions

This page explains how the landing zone uses subscriptions: the recommended model for customers, and the single subscription this project runs in today. Use it as a quick reference when someone asks how many subscriptions they need, or where a workload should go.

A subscription is a boundary for access, policy, quotas, and billing. Subscriptions are free, so the question is how much separation you need, not cost.

For the groups that subscriptions sit in, see [Management groups](management-groups.md).

## Current setup: One subscription

This project runs everything in **one subscription**, and the subscription sits in `alz-platform`:

```
Tenant Root Group
└── alz
    ├── alz-platform          ← the one subscription: bootstrap, platform, and test workloads
    ├── alz-landingzones
    │   ├── alz-corp          (empty)
    │   └── alz-online        (empty)
    ├── alz-sandbox           (empty)
    └── alz-decommissioned    (empty)
```

What this means:

- **Every layer deploys to the same subscription.** `bootstrap`, `20-management`, `30-connectivity`, and any test workload share it.
- **Only `alz` and `alz-platform` policies apply.** A subscription can sit in only one management group, so the policies on `alz-corp`, `alz-online`, and `alz-sandbox` don't reach anything yet.
- **You can't see workload policies in action.** For example, the corp rule that denies public IP addresses won't block anything until a subscription sits in `alz-corp`.
- **The empty groups still matter.** They're ready for the first workload subscription, so adding one doesn't change the hierarchy.

One subscription is fine for a demo or a trial. It isn't the recommended setup for a customer's production environment.

## Recommended model for customers

| Subscription | Management group | Holds | How many |
|---|---|---|---|
| Platform | `alz-platform` | Log Analytics, the hub network, private Domain Name System (DNS) zones, and the pipeline identities. | Exactly one |
| Workload, production | `alz-corp` or `alz-online` | Production resources for one workload. | One per workload |
| Workload, nonproduction | `alz-corp` or `alz-online` | Dev and test resources for the same workload. | One per workload, recommended |
| Sandbox | `alz-sandbox` | Experiments. | Optional |

A small company starts with **two or three subscriptions**: one platform subscription, plus one or two for its first workload. It adds more as it adds workloads.

## Why the model looks like this

### One platform subscription, not three

Full ALZ splits the platform into separate identity, management, and connectivity subscriptions. Small companies usually have one platform team, often one person, so the split adds overhead without real isolation.

### Separate production from nonproduction

CAF recommends this split. Separate subscriptions keep a dev mistake, or a dev admin, away from production, and they give each environment its own quotas and cost reports.

### One workload per subscription where you can

Billing per workload stays clear, and each workload has its own quotas and access. A small customer can share one subscription between a few small workloads by using resource groups, but that's a compromise, not the goal.

## How the Terraform supports growth

Each layer has its own `subscription_id` variable. Today, every layer points to the same subscription.

To grow, follow these steps:

1. Create the new subscription.
2. Move it into the right management group.
3. Change `subscription_id` in that layer's `terraform.tfvars`.

You don't change any code. For example, to move connectivity into its own subscription, you change only the value in `platform/30-connectivity/terraform.tfvars`.

> [!WARNING]
> Changing `subscription_id` on a layer that's already deployed makes Terraform plan to destroy the resources in the old subscription and create them in the new one. Review the plan, and move or re-create resources on purpose.

## How this differs from full ALZ

| Full ALZ | This project | Why |
|---|---|---|
| Three platform subscriptions: identity, management, and connectivity | One platform subscription | One small platform team doesn't need the split. |
| Many workload subscriptions from day one | Start with two or three subscriptions, and grow | Customers add subscriptions as they add workloads. |

The subscription counts are this project's own recommendation, not official guidance. The principles behind them, separating environments and treating a subscription as a unit of management, come from the CAF guidance in the next section.

## Learn more

- [Subscription considerations and recommendations](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-subscriptions) on Microsoft Learn
- [Management groups](management-groups.md) in this repository
