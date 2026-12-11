# hub-lookup

This data-only module reports which shared features the hub has: Azure Firewall, a VPN or ExpressRoute gateway, the point-to-site VPN client range, and the DNS Private Resolver. A landing zone passes what it finds to [`subscription-vending`](../subscription-vending/), so you switch hub features only in `20-connectivity`, and every spoke follows. See [ADR 0023](../../docs/adr/0023-hub-lookup-and-shared-settings.md).

It wraps no AVM module and creates nothing. HashiCorp's [Module Composition](https://developer.hashicorp.com/terraform/language/modules/develop/composition) guide describes this pattern as a data-only module: the caller looks up what already exists and passes it to the module that needs it.

## How it finds the hub

It builds the hub's names with [`modules/naming`](../naming/), from `location` and the hub's own environment and instance, the same way `subscription-vending` does. Then it lists firewalls, virtual network gateways, and DNS resolvers in the hub resource group.

It lists instead of looking up each resource by name, because a list returns nothing when a feature is off, while a lookup by name fails the plan. The hub resource group must exist, so the plan still fails early when `20-connectivity` isn't deployed.

The firewall and the resolver must have the names that `20-connectivity` gives them. Any VPN or ExpressRoute gateway in the hub resource group counts.

## Cost

None. It only reads from Azure Resource Manager.

## Example

```hcl
module "hub" {
  source = "../../../../modules/hub-lookup"

  connectivity_subscription_id = var.connectivity_subscription_id
  location                     = var.location
}

module "vending" {
  source = "../../../../modules/subscription-vending"
  # ...

  route_internet_through_hub_firewall = module.hub.has_firewall
  use_hub_gateway                     = module.hub.has_gateway
  vpn_client_address_pool             = module.hub.has_firewall ? module.hub.vpn_client_address_pool : null
  spoke_dns_mode                      = module.hub.has_dns_resolver ? "resolver" : "links"
}
```

[`corp-example`](../../examples/demo/landing-zones/corp-example/main.tf) adds an opt-out flag for each feature.

## Tests

The offline tests fake hubs with different features. They need no Azure sign-in:

```bash
cd modules/hub-lookup
terraform init
terraform test
```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| azapi | >= 2.12 |

## Providers

| Name | Version |
| ---- | ------- |
| azapi | 2.14.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| hub\_naming | ../naming | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource_list.dns_resolvers](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource_list) | data source |
| [azapi_resource_list.firewalls](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource_list) | data source |
| [azapi_resource_list.gateways](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource_list) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| connectivity\_subscription\_id | ID of the connectivity subscription that holds the hub network. | `string` | n/a | yes |
| location | Azure region of the hub, for example, polandcentral. modules/naming turns it into the region code in the hub's names. | `string` | n/a | yes |
| hub | Where to find the hub that 20-connectivity builds. The same shape as the hub input of modules/subscription-vending, so a caller can pass one value to both. Leave a name null to build it from modules/naming with the hub's environment and instance. | ```object({ environment = optional(string, "prod") instance = optional(string, "001") resource_group_name = optional(string) virtual_network_name = optional(string) dns_resource_group_name = optional(string) firewall_name = optional(string) dns_resolver_name = optional(string) vm_dns_zone_name = optional(string) })``` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| has\_dns\_resolver | True when the hub has its DNS Private Resolver, the one that 20-connectivity creates with enable\_private\_dns\_resolver. |
| has\_firewall | True when the hub has its Azure Firewall, the one that 20-connectivity creates with enable\_firewall. |
| has\_gateway | True when the hub has a VPN or ExpressRoute gateway, so spokes can use it through gateway transit. |
| resource\_group\_name | Name of the hub resource group that the module searched. |
| vpn\_client\_address\_pool | IP range of the hub's point-to-site VPN clients. Null when the hub has no VPN gateway, or when point-to-site is off. |
<!-- END_TF_DOCS -->
