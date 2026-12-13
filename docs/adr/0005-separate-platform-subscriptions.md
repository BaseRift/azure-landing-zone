# 0005: Full CAF platform hierarchy with separate platform subscriptions

- **Status:** Accepted. The placement owner is superseded by [ADR 0008](0008-landing-zones-before-vending.md).
- **Date:** 2026-11-25

## Context

The CAF [subscription design area](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/resource-org-subscriptions) has an explicit rule for platform subscriptions:

<!-- vale Microsoft.Contractions = NO -->
> Do not combine platform responsibilities into a single subscription. This approach ensures that you can apply different policies and role assignments to each platform area. It also ensures that billing is separated for each area.
<!-- vale Microsoft.Contractions = YES -->

Full ALZ has four platform areas, management, connectivity, identity, and security, each with its own subscription and management group under Platform. A small company doesn't run domain controllers or Microsoft Sentinel on day one, so identity and security subscriptions would stay empty.

We had three options:

- **One platform subscription:** Simplest, but it goes against the CAF rule, and we'd have to defend the deviation to every customer.
- **Groups and subscriptions only for what we deploy:** Management and connectivity.
- **The full platform hierarchy, with subscriptions only for what we deploy:** Four groups, two subscriptions.

## Decision

Build the full platform hierarchy, and place subscriptions only where we deploy:

- **Groups:** `alz-management`, `alz-connectivity`, `alz-identity`, and `alz-security`, all under `alz-platform`. Their names follow the `<prefix>-<area>` pattern that full ALZ uses.
- **Subscriptions:** A management subscription for the Log Analytics workspace and the `bootstrap` resources, and a connectivity subscription for the hub network. `alz-identity` and `alz-security` stay empty until a customer needs them.
- **Archetypes:** `identity_lite` keeps three of the four full ALZ assignments, and drops `Deploy-VM-Backup` for cost. The other three archetypes are empty. Full ALZ has none at management and security, and ADR 0003 drops `Enable-DDoS-VNET` at connectivity for cost.
- **`bootstrap`:** Lives in the management subscription. The ALZ accelerator's [planning guide](https://azure.github.io/Azure-Landing-Zones/accelerator/0_planning/) says: "We recommend using the Management subscription for bootstrap resources."
- **Placement owner:** `30-governance` places the platform subscriptions. Subscription vending places workload subscriptions. Exactly one Terraform state owns each placement, so two layers can't fight over a subscription.
- **Not included:** The library's `local` group for Azure Local disconnected operations. The CAF conceptual architecture doesn't show it, and few small companies need it.

## Consequences

- The platform side matches the CAF conceptual architecture, so anyone who knows ALZ recognizes it, and a customer's auditor doesn't find a deviation to question.
- Adding an identity or security subscription takes one `subscription_placement` entry, with no hierarchy change.
- Access and cost reports split by subscription, without tags.
- `alz-platform` holds no subscriptions directly. It keeps the assignments that all platform areas share.
- `10-management` and `30-governance` take `management_subscription_id`, and `30-governance` also takes `connectivity_subscription_id`. A validation rule stops you from passing the same ID twice.
- Policies on the empty groups apply to nothing until a subscription moves in.
