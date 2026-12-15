# 0023: Landing zones follow the hub, and layers share one settings file

- **Status:** Accepted
- **Date:** 2026-12-11

## Context

Two kinds of values repeat across the layers in `examples/demo/`:

- **Hub features.** `20-connectivity` turns on the firewall, the VPN gateway, and the DNS Private Resolver. Each landing zone then repeats those facts with `route_internet_through_hub_firewall`, `use_hub_gateway`, `vpn_client_address_pool`, and `spoke_dns_mode`. When the two disagree, the spoke breaks. For example, after the VPN gateway was turned off in the hub, the spoke still routed VPN clients to a gateway that no longer existed, and its deployment failed.
- **Shared IDs.** Every layer's `terraform.tfvars` repeats the tenant ID and the subscription IDs. A GitHub Actions pipeline will need to pass them to every layer the same way.

HashiCorp's [Module Composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition) guide recommends dependency inversion: "make the module take the object it needs as an argument," and let the caller look it up. It describes data-only modules for that lookup. Terraform's [variable precedence](https://developer.hashicorp.com/terraform/language/values/variables#variable-definition-precedence) loads `terraform.tfvars` first and `-var-file` files last, and it warns, but doesn't fail, when a variable file sets a variable that the root doesn't declare.

## Decision

- **A data-only module, `modules/hub-lookup`, reports what the hub has:** its firewall, any VPN or ExpressRoute gateway, the VPN client range, and its DNS Private Resolver. It lists each resource type in the hub resource group, because a list returns nothing when a feature is off, while a lookup by name fails the plan.
- **The landing zone root passes what it finds to `modules/subscription-vending`.** The vending module keeps its explicit inputs. The root's flags now mean "use it when the hub has it": `route_internet_through_hub_firewall` and `use_hub_gateway` default to `true`, `spoke_dns_mode` defaults to `auto`, and `vpn_client_address_pool` comes from the hub gateway. Setting a flag to `false` opts the spoke out.
- **One shared file, `examples/demo/shared.tfvars`, holds the values that several layers use:** the tenant ID, the management and connectivity subscription IDs, and optionally the location, tags, and telemetry setting. `scripts/deploy-all.ps1` and `scripts/destroy-all.ps1` pass it to every layer with `-var-file`.
- **Each value lives in one file.** Because `-var-file` wins over `terraform.tfvars`, `Get-VarFileArgument` in `scripts/Layers.psm1` refuses a variable that both files set. The owner stays in each layer, because a workload team and the platform team can differ.
- **Feature flags stay in the layer that owns them.** Hub features are switched only in `20-connectivity`, and VM monitoring only in `30-governance`. A shared file of flags would add a second place to look without removing a copy.

This decision amends ADR 0009 (the default mode is now `auto`, not `links`), ADR 0010 (a spoke routes through the firewall when it exists, unless it opts out), and ADR 0011 (the VPN client range comes from the hub).

## Consequences

- Turning a hub feature on takes one change, in `20-connectivity`. Apply the hub, and then the landing zones, in the order `deploy-all.ps1` already uses.
- Turning a gateway off takes two steps. Azure can refuse to delete a gateway while peerings use it as a remote gateway, so set `use_hub_gateway = false` in each landing zone and apply it first. Then turn off the gateway in `20-connectivity`.
- A landing zone's plan depends on the hub's live state, not only on its own files. The `hub_features` output shows what the spoke found. In a pipeline, a pull request plans the spoke against the current hub, not the hub after the change. That's true of any design with one state for each layer.
- To run one layer by hand, add the shared file: `terraform plan "-var-file=../../shared.tfvars" -out tfplan`. In `bootstrap`, which is one folder less deep, the path is `../shared.tfvars`. In PowerShell, keep the quotes, or PowerShell splits the argument at the dot.
- Each layer warns about shared values it doesn't declare, such as `connectivity_subscription_id` in `10-management`. `-compact-warnings` keeps it to one line.
- A pipeline job writes `shared.tfvars` from a GitHub environment variable and reuses `Get-VarFileArgument`, so local runs and pipeline runs pass the same values.
- `modules/subscription-vending` has no breaking change. Callers outside `examples/demo/` can keep passing explicit values, or call `hub-lookup` too.
