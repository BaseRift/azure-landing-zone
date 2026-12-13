# 0008: Landing zones before subscription vending

- **Status:** Accepted
- **Date:** 2026-11-26

## Context

The first workload needs a spoke network in its own subscription, peered to the hub. CAF builds this through [subscription vending](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/subscription-vending): "The platform team should always create virtual networks that peer to a central hub." The workload team then deploys its own resources into the landing zone.

AVM ships a pattern module for this, [`Azure/avm-ptn-alz-sub-vending`](https://registry.terraform.io/modules/Azure/avm-ptn-alz-sub-vending/azure/0.3.4). It works on an existing subscription, and creates the resource groups, the network, the subnets with network security groups, and the peering in both directions. The roadmap planned a `modules/spoke-network` wrapper, but it would mostly repeat this module.

This project has no subscription vending yet: no config files in `landing-zones/`, and no pipeline that reads them. [ADR 0005](0005-separate-platform-subscriptions.md) also said vending places workload subscriptions in their management groups.

## Decision

- **Spoke:** Each landing zone is a root module in `landing-zones/<name>/` that calls `avm-ptn-alz-sub-vending` directly, with one state for each landing zone. There's no `modules/spoke-network`.
- **Placement:** `30-governance` places every subscription, platform and landing zone, through its `landing_zone_subscriptions` variable. This replaces the placement rule in ADR 0005. The vending module runs with `subscription_management_group_association_enabled = false`.
- **Workloads:** Workload resources, such as VMs, live in `workloads/<name>/`, one root module and state each. They find the spoke by its deterministic names.
- **Order:** Apply `30-governance` with the new subscription first. Then apply the landing zone, and then the workload. The corp policies apply before anything exists in the subscription.

The Architecture Center supports one state for each landing zone: "For Terraform implementations, use a dedicated state file for each workload landing zone subscription." See [Subscription vending implementation guidance](https://learn.microsoft.com/azure/architecture/landing-zones/subscription-vending). The `workloads/` folder name is this project's choice.

## Consequences

- Spokes come from an AVM module that the ALZ team maintains, so this project has no spoke code to maintain.
- All placements sit in one state, so two layers can't fight over a subscription, and governance shows every subscription's group in one place.
- Adding a landing zone takes three applies in three folders, and a change to `30-governance`. Subscription vending will replace the hand-written `landing-zones/<name>/` folders with config files, and keep the same module.
- The workload layer depends on names that the landing zone builds. A comment in each `locals.tf` says to keep them in step.
- The vending module defaults `enable_telemetry` to `true`, and the gateway settings of the hub peering to `true`. Each landing zone sets them explicitly. Azure rejects the gateway settings while the hub has no gateway.

> [!NOTE]
> The workload and the landing zone now read the spoke's names from `modules/naming`, which has tests. No comment has to keep them in step.
