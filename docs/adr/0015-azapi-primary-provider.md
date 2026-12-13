# 0015: Use azapi for hand-written code

- **Status:** Accepted
- **Date:** 2026-12-02

## Context

Terraform has two Microsoft providers for Azure. Most code in this repository comes from AVM modules, but each layer also has a few hand-written resources and data sources, such as role assignments, DNS zone links, and lookups of resources from earlier layers. Each of those needs one of the two providers:

- **`azurerm`** has typed, curated resources, such as `azurerm_role_assignment` with `role_definition_name`. Microsoft Learn calls it "the right default for most teams building on Azure." See [Choose between `azurerm` and `azapi`](https://learn.microsoft.com/azure/developer/terraform/provider-selection-azurerm-vs-azapi). The same page accepts a strategy with `azapi` as the primary provider, and says the two providers "are designed to work side by side."
- **`azapi`** is a thin layer over the Azure Resource Manager (ARM) REST API. You write the resource type, the API version, and the request body. The AVM specification makes it mandatory for modules: "Every new AVM Terraform module … MUST use Azure/azapi for every Azure control-plane resource," and `azurerm` must not be used for role assignments, networking, or monitoring resources. See [TFFR3](https://azure.github.io/Azure-Verified-Modules/spec/TFFR3). That rule covers module authors, not repositories that consume the modules, like this one.

Almost every hand-written block here reaches a subscription other than the provider's own. `30-governance` reads from the management and connectivity subscriptions. `modules/subscription-vending` reads the hub and writes DNS zone links in the connectivity subscription. Workloads read the Azure Monitor Agent identity from the management subscription.

An `azurerm` provider block is tied to one subscription, and its data sources can't take another one. Each extra subscription needs an aliased provider. A module can't create its own providers, so `modules/subscription-vending` would need `configuration_aliases`, and every landing zone would have to pass in a connectivity provider. One `azapi` provider reaches any subscription through `parent_id`.

## Decision

- Write hand-written resources and data sources with `azapi`, in every layer and module except `bootstrap`.
- Add `azurerm` to a layer only when an AVM module in it requires the provider, and don't write `azurerm_*` blocks there.
- Keep `bootstrap` on plain `azurerm`. It runs once by hand, with local state, and minimal dependencies matter more there than consistency.
- Use the `azapi` provider functions, such as `provider::azapi::subscription_resource_id`, to build resource IDs, instead of string templates.

The main reason is cross-subscription access with one provider in a hub-and-spoke layout. Alignment with AVM, whose modules this repository calls, is a second reason.

## Consequences

- Each layer has one Azure provider for its own code, and a layer that touches three subscriptions has no aliased providers.
- `modules/subscription-vending` stays one module call for each landing zone, as [ADR 0012](0012-spoke-module.md) intends.
- The code reads like the AVM modules around it, which also use `azapi`.
- The code is more verbose. You write API versions, role definition GUIDs, and request bodies, and a role assignment needs a GUID name, which `uuidv5` builds. Comments name the role next to its GUID.
- Plan output shows request bodies, not typed arguments, so a reviewer needs to know the ARM schema better.
- API versions are pinned in each block, so they don't move with a provider upgrade. Update them on purpose.
- This goes against the general default in Microsoft Learn. Revisit it if the repository gains layers that use `azurerm`-only features, or if AVM stops requiring `azapi`.
