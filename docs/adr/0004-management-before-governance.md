# 0004: Deploy management before governance

- **Status:** Proposed
- **Date:** 2026-11-15

## Context

The first layer order was governance, then management, then connectivity. It put governance first, because it builds the management group hierarchy that everything else sits in.

Three policy assignments in governance send logs to the Log Analytics workspace that the management layer creates: `Deploy-AzActivity-Log`, `Deploy-Diag-LogsCat`, and `Deploy-MDFC-Config-H224`. We planned to pass the workspace ID before the workspace existed, because the ID is deterministic.

The plan showed that this isn't enough. `avm-ptn-alz` creates six role assignments for those policies' managed identities **on the workspace itself**. Azure can't create a role assignment on a resource that doesn't exist, so the first governance apply would fail partway through.

The workspace doesn't need anything from governance. It only needs the platform subscription, which already exists.

## Decision

Swap the first two layers:

1. `10-management`: Log Analytics workspace and data collection rules.
2. `20-governance`: Management groups, policies, and subscription placement.
3. `30-connectivity`: unchanged.

`20-governance` looks the workspace up with a data source instead of building its ID. If `10-management` isn't deployed, the governance plan fails early with `Resource not found`, before anything changes.

Order layers by what their resources need, not by how important they seem.

## Consequences

- Governance builds the hierarchy and all policy role assignments in one apply.
- The workspace exists for a short time before its subscription is under policy. Nothing else runs in that window, so the risk is small.
- The same rule applies later. When `Deploy-Private-DNS-Zones` is turned on, its role assignments target the private DNS zones, so `30-connectivity` must exist before that change to governance.
- This matches Microsoft's [`management` example](https://github.com/Azure/terraform-azurerm-avm-ptn-alz/tree/main/examples/management) for `avm-ptn-alz`, which creates the workspace before the ALZ module and passes it in as a dependency.
