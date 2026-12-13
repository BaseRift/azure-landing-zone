# 0003: Trimmed ALZ library on avm-ptn-alz

- **Status:** Accepted
- **Date:** 2026-11-15

## Context

This project is built for small businesses and designed to grow with them into medium-sized ones. Its defaults have to fit a small company, without blocking that growth. The full Azure landing zone (ALZ) architecture has 12 management groups and assigns 122 policies in the groups we use. Some of those policies turn on paid services, such as Azure DDoS Network Protection at about USD 3,000 a month.

There are two options:

- **Plain `azurerm` resources:** Create management groups and assign a few built-in policies. It's simple to read, but the project would maintain its own policy set and drift from ALZ.
- **`Azure/avm-ptn-alz` with a custom library:** Use Microsoft's module and policy library, and trim them. Microsoft's guidance on [tailoring the Azure landing zone architecture](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/tailoring-alz) supports adapting ALZ to your requirements.

## Decision

Use `avm-ptn-alz` with the official ALZ library and a custom library in `platform/30-governance/lib/`:

- **Hierarchy:** Eleven management groups, described in [Management groups](../management-groups.md). [ADR 0005](0005-separate-platform-subscriptions.md) explains the four platform groups.
- **Policies:** 28 assignments, listed with reasons in [Policies](../policies.md).
- **Root group:** An archetype override that removes nine assignments from the library's `root` archetype. The base archetype also deploys the ALZ policy definitions that the other groups need.
- **Child groups:** Custom archetypes that list each assignment to keep (allow-lists), so a library upgrade can't add assignments without a code change.
- **Versions:** Pin the module and the library to exact versions: module `0.22.0`, library `platform/alz/2026.11.0`.

## Consequences

- The trimmed set is a default, not a limit. [Policies](../policies.md) lists each dropped assignment with when to add it back, and expensive network features in `20-connectivity` sit behind feature flags. A growing customer turns those on without a redesign.
- Customers can grow into full ALZ by adding groups and assignments, without a rewrite.
- Microsoft maintains the policy definitions. We maintain only the short lists of what to keep.
- Each library upgrade needs a manual review of new and changed assignments. The allow-lists make that review explicit.
- The layer needs the `alz` and `azapi` providers, and it deploys about 190 unused-until-assigned definitions at the root group. This matches full ALZ, so customers' auditors see familiar definitions.
- The root override still inherits new root assignments from future library releases. Review `terraform plan` for new assignments at `alz` on each upgrade.
