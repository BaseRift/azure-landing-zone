# 0004: Deploy governance last

- **Status:** Accepted
- **Date:** 2026-11-25

## Context

The platform has three layers with separate states: management, connectivity, and governance. See [ADR 0006](0006-one-state-per-layer.md). Terraform doesn't order resources across states, so the layers need a fixed deploy order.

Governance builds the management group hierarchy that every subscription sits in, so it looks like the natural first layer. But some of its policies point at resources that the other layers create, and `avm-ptn-alz` creates role assignments for those policies' managed identities on the resources themselves:

| Policy | Needs | Created by |
|---|---|---|
| `Deploy-AzActivity-Log`, `Deploy-Diag-LogsCat`, `Deploy-Diag-AppService`, `Deploy-Diag-FunctionApp`, and `Deploy-MDFC-Config-H224` | The Log Analytics workspace | Management |
| `Deploy-Private-DNS-Zones` | The private DNS zones | Connectivity |

Azure can't create a role assignment on a resource that doesn't exist. Building the IDs from names isn't enough: a governance apply before those resources exist fails partway through.

Management and connectivity don't need anything from governance, or from each other. They only need their subscriptions, which exist before any layer runs.

## Decision

Deploy the layers in this order, and number them to match:

1. `10-management`: the Log Analytics workspace.
2. `20-connectivity`: the hub network and the private DNS zones.
3. `30-governance`: the management groups, the policies, and the subscription placements.

`30-governance` looks up the workspace and the private DNS zones' resource group with data sources. If an earlier layer isn't deployed, the governance plan fails early with `Resource not found`, before anything changes.

Order layers by what their resources need, not by how important they seem. A layer can depend on earlier layers, never on a later one.

### Alternatives considered

- **One root module with one state.** Terraform would order all resources through references, so no fixed layer order would be needed. [ADR 0006](0006-one-state-per-layer.md) explains why the platform uses one state per layer instead: blast radius, plan time, and separate permissions per layer.
- **Calling the layers from `bootstrap`.** This is the one-state option with extra drawbacks:
  - `bootstrap` keeps local state permanently, so the whole platform would end up in local state. See [ADR 0002](0002-local-state-first.md).
  - `bootstrap` creates the state storage and the pipeline identities that the layers rely on, so it has to exist before them and outlive them.
  - Each layer has its own provider configuration, pinned to its subscription. HashiCorp says: "A module intended to be called by one or more other modules must not contain any provider blocks." See [Providers within modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers). Every layer would need to change.

## Consequences

- A fresh deployment applies each layer once, in numeric order. Governance creates the hierarchy, all policies, and all policy role assignments in one apply.
- The workspace and the hub exist for a short time before governance. During that time, no policy applies to them, and their subscriptions sit under the Tenant Root Group. Neither has public endpoints by default, so the risk is small.
- `DeployIfNotExists` policies don't act on resources that already exist. After the first governance apply, run `platform/30-governance/scripts/policy-remediation.ps1`, so that the earlier resources get what the policies deploy, such as diagnostic settings. See [ADR 0007](0007-diagnostics-through-policy.md).
- Deny policies, such as `Allowed-Locations`, can't block what earlier layers create before governance exists. Compliance results show any violation after the first scan, and the next update to that resource is denied.
- This matches Microsoft's [`management` example](https://github.com/Azure/terraform-azurerm-avm-ptn-alz/tree/main/examples/management) and [`privatednszones` example](https://github.com/Azure/terraform-azurerm-avm-ptn-alz/tree/main/examples/privatednszones) for `avm-ptn-alz`. Both create the dependent resources before the ALZ module.
