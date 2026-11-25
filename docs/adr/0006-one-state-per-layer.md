# 0006: One Terraform state per platform layer

- **Status:** Proposed
- **Date:** 2026-11-25

## Context

The platform has three areas: management, governance, and connectivity. You can deploy them from one root module with one state, or split them into layers that each have their own state.

One state is simpler to run. Terraform orders every resource for you, and outputs pass directly between areas. But every plan refreshes and shows the whole platform, so every change carries the full blast radius. `avm-ptn-alz` creates hundreds of policy resources, so one state also makes every plan slow.

HashiCorp's [workspace best practices](https://developer.hashicorp.com/terraform/cloud-docs/workspaces/best-practices) recommend that you split configuration by blast radius, rate of change, and who has access. The three areas differ on all three:

- Policy and management groups are stable, and a mistake there affects every subscription.
- Hub networking changes often, as you add spokes and DNS zones.
- In CAF, management and connectivity are separate platform duties. A future pipeline can give each layer an identity with only the roles that layer needs.

## Decision

Deploy each platform area as its own root module in `platform/`, with its own state:

- `10-management`, `20-governance`, and `30-connectivity` each have one state. After the state migration, they share `backend.hcl` and set only their own `key`.
- `bootstrap/` keeps its own local state permanently. See [ADR 0002](0002-local-state-first.md).
- A layer finds values from an earlier layer with a data source and a deterministic name. Use read-only `terraform_remote_state` only when a lookup isn't possible. This follows HashiCorp's [`terraform_remote_state` docs](https://developer.hashicorp.com/terraform/language/state/remote-state-data), which recommend that you publish data explicitly instead of reading another configuration's state.
- Don't split further. A state for each resource type would add coordination cost without reducing risk much.

## Consequences

- A mistake in one layer can't change resources in another, and each plan is smaller and faster to review.
- Terraform doesn't order resources across states. You apply layers in numeric order, and a future pipeline must do the same. [ADR 0004](0004-management-before-governance.md) explains why management comes first.
- Some dependencies run backward. `Deploy-Private-DNS-Zones` in `20-governance` needs the private DNS zones from `30-connectivity`, and `avm-ptn-alz` creates role assignments on those zones. Building the zone IDs as strings isn't enough. So governance deploys the assignment with `enforcement_mode = "DoNotEnforce"`. After `30-connectivity` exists, a second governance apply turns on enforcement.
- Moving a resource between layers is expensive. It needs `removed` and `import` blocks, or `terraform state mv` across states. Choose the right layer when you add a resource.
