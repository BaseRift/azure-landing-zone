# 0004: Deploy management before governance

- **Status:** Accepted
- **Date:** 2026-11-15

## Context

Governance builds the management group hierarchy that every subscription sits in, so it looks like the natural first layer. But three of its policy assignments send logs to the Log Analytics workspace that the management layer creates: `Deploy-AzActivity-Log`, `Deploy-Diag-LogsCat`, and `Deploy-MDFC-Config-H224`.

The workspace ID is deterministic, so governance could build it from the name before the workspace exists. That isn't enough. `avm-ptn-alz` creates six role assignments for those policies' managed identities **on the workspace itself**. Azure can't create a role assignment on a resource that doesn't exist, so a governance apply before the workspace exists would fail partway through.

The workspace doesn't need anything from governance. It only needs the management subscription, which exists before any layer runs.

## Decision

Deploy the layers in this order:

1. `10-management`: Log Analytics workspace.
2. `20-governance`: Management groups, policies, and subscription placement.
3. `30-connectivity`: Hub network.

`20-governance` looks the workspace up with a data source instead of building its ID. If `10-management` isn't deployed, the governance plan fails early with `Resource not found`, before anything changes.

Order layers by what their resources need, not by how important they seem.

## Consequences

- Governance builds the hierarchy and all policy role assignments in one apply.
- The workspace exists for a short time before its subscription is under policy. Nothing else runs in that window, so the risk is small.
- The same rule applies later. When `Deploy-Private-DNS-Zones` is turned on, its role assignments target the private DNS zones, so `30-connectivity` must exist before that change to governance.
- This matches Microsoft's [`management` example](https://github.com/Azure/terraform-azurerm-avm-ptn-alz/tree/main/examples/management) for `avm-ptn-alz`, which creates the workspace before the ALZ module and passes it in as a dependency.
