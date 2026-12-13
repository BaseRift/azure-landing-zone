# subscription-vending

This module turns an existing workload subscription into a spoke landing zone attached to the hub that `examples/demo/platform/20-connectivity` builds. Each folder in [`examples/demo/landing-zones/`](../../examples/demo/landing-zones/) calls it once. See [ADR 0012](../../docs/adr/0012-spoke-module.md).

It wraps one AVM module: [`Azure/avm-ptn-alz-sub-vending`](https://registry.terraform.io/modules/Azure/avm-ptn-alz-sub-vending/azure/0.3.4), the module CAF subscription vending is built on. It uses that module on an existing subscription, so it doesn't create a subscription or move one. `30-governance` places the subscription. See [ADR 0008](../../docs/adr/0008-landing-zones-before-vending.md).

## What it adds to the AVM module

- **Names and tags** from [`modules/naming`](../naming/), in the CAF pattern, with `managed_by`, `layer`, and `owner` tags.
- **Hub lookups by name**, so a landing zone never reads the hub's state. The hub names come from `modules/naming` with the hub's own environment and instance.
- **Subnets with secure defaults:** a network security group on each subnet, and no default outbound access.
- **Name resolution** in two modes, `links` and `resolver`, plus the VM autoregistration link.
- **Internet egress** through the hub firewall, with the VPN return route, when the spoke opts in.
- **Every cost flag set explicitly**, so an AVM upgrade can't turn one on. Telemetry is off unless you opt in.

The module takes explicit inputs for the hub's features. To follow the hub instead of repeating its flags, look them up with [`modules/hub-lookup`](../hub-lookup/) and pass its outputs in, as [`corp-example`](../../examples/demo/landing-zones/corp-example/main.tf) does. See [ADR 0023](../../docs/adr/0023-hub-lookup-and-shared-settings.md).

### Not included yet

- **Budgets.** The AVM module can create a cost budget with alerts for each landing zone, but this module sets `budget_enabled = false` for now. Budgets will come later, behind a flag. See the [roadmap](../../docs/roadmap.md).

## What it creates

For a landing zone with `workload = "corp-example"` and the default `app` subnet:

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-corp-example-network-prod-plc-001` | Holds the spoke network and its network security groups. |
| Resource group | `NetworkWatcherRG` | Azure creates this group for Network Watcher with the first network in a region. The AVM module recommends managing it, so it gets tags. |
| Virtual network | `vnet-corp-example-prod-plc-001` | The spoke. |
| Subnet, one for each key in `subnets` | `snet-corp-example-app-prod-plc-001` | No default outbound access. |
| Network security group, one for each subnet | `nsg-corp-example-app-prod-plc-001` | The `Deny-Subnet-Without-Nsg` policy requires one. |
| Route table, one for each subnet | `rt-corp-example-app-prod-plc-001` | Only when `route_internet_through_hub_firewall = true`. |
| Peering | `peer-corp-example-to-hub-prod-plc-001` | Spoke to hub. |
| Peering | `peer-hub-to-corp-example-prod-plc-001` | Hub to spoke, created in the **connectivity subscription**. |
| Private DNS zone links | `vnetlink-corp-example-prod-plc-001`, in each hub zone | Only when `spoke_dns_mode = "links"`, the default. Created in the hub's DNS resource group, in the **connectivity subscription**. |
| Private DNS zone link | `vnetlink-corp-example-prod-plc-001`, in `polandcentral.azure.local` | With autoregistration, so the spoke's VMs get DNS names. |
| Resource providers | `Microsoft.Compute`, `Microsoft.DevTestLab`, `Microsoft.Network`, `microsoft.insights`, `Microsoft.Security` | Registered on the subscription, with the `EncryptionAtHost` feature, so workloads and policies can deploy. |

## Cost

The resources this module creates are free, but traffic isn't. Virtual networks, subnets, network security groups, route tables, and resource groups have no charge. Private DNS zone links have no meter in the [Azure retail prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices). DNS queries cost USD 0.40 per million. Peering within one region is billed per GB of data that crosses it, in both directions. See [Virtual network pricing](https://azure.microsoft.com/pricing/details/virtual-network/).

The features this module connects to cost money in the hub: the firewall, the resolver, and the VPN gateway. See the [`connectivity` module README](../connectivity/README.md#cost).

## Key concepts

### Subnets

`subnets` is a map. The key is the name part, and `netnum` picks the block of `address_space`: with a `/24` and the default `/26`, `netnum = 0` is the first quarter, and `netnum = 1` the second. The module rejects two subnets with the same range.

```hcl
subnets = {
  app  = { netnum = 0 }                     # 10.0.4.0/26
  data = { netnum = 1 }                     # 10.0.4.64/26
  web  = { netnum = 4, prefix_length = 27 } # 10.0.4.128/27
}
```

Changing a key, its `netnum`, or its `prefix_length` re-creates the subnet, and everything in it.

### Internet access

Every subnet has `default_outbound_access_enabled = false`, so by default nothing in the spoke can reach the internet. That's the safest default. But Windows needs outbound access for activation and Windows Update. See [Default outbound access](https://learn.microsoft.com/azure/virtual-network/ip-services/default-outbound-access).

In the [hub-spoke reference architecture](https://learn.microsoft.com/azure/architecture/networking/architecture/hub-spoke), "The firewall is the primary egress point for traffic from peered spoke virtual networks to the internet." To give the spoke internet access:

1. In `20-connectivity`, set `enable_firewall = true`, and apply.
2. In the landing zone, set `route_internet_through_hub_firewall = true`, and apply.

The second step adds a route table to each subnet. Its route sends `0.0.0.0/0` to the firewall's private IP. The module looks up the IP by the firewall's name, so the plan fails if the firewall doesn't exist yet. The firewall allows web traffic and Windows activation. See [Internet egress](../connectivity/README.md#internet-egress) and [ADR 0010](../../docs/adr/0010-egress-through-hub-firewall.md).

Bastion, DNS, and anything else in the hub still work, because Azure picks the most specific route. The peering adds routes for the hub's range, which beat `0.0.0.0/0`, so that traffic goes direct and returns the same way. The route tables turn off BGP route propagation, so a VPN or ExpressRoute gateway can't add routes that skip the firewall. See [Virtual network traffic routing](https://learn.microsoft.com/azure/virtual-network/virtual-networks-udr-overview).

There's one exception, for point-to-site VPN users. Without a route for their IPs, replies to them follow `0.0.0.0/0` to the firewall, which drops them because it never saw the request. Set `vpn_client_address_pool` to the `vpn_client_address_pool` output of `20-connectivity`, and each route table gets a second route that sends those replies straight to the hub's VPN gateway. VPN traffic to the spoke skips the firewall. See [ADR 0011](../../docs/adr/0011-point-to-site-vpn-with-entra-id.md).

Firewall *rules* aren't in this module. `20-connectivity` owns the firewall policy.

### Peering and gateways

The AVM module sets `use_remote_gateways` on the spoke side and `allow_gateway_transit` on the hub side to `true` by default. Azure rejects those settings while the hub has no VPN or ExpressRoute gateway. This module ties both to `use_hub_gateway`, which defaults to `false`. Set it to `true` after the hub gateway exists, so point-to-site VPN users can reach the spoke. The network security groups need no new rule: their default `AllowVnetInBound` rule uses the `VirtualNetwork` service tag, which includes the VPN client range.

### Name resolution

Private DNS zones answer only in the networks linked to them, and peering doesn't change that. The hub's zones are linked only to the hub. So each spoke needs two things, and they solve different problems:

| Need | Solved by | How |
|---|---|---|
| **Look up** private endpoints, such as `mystorage.privatelink.blob.core.windows.net` | `spoke_dns_mode` | `links`, the default: the spoke links to every hub zone and keeps Azure's default DNS. `resolver`: the spoke's DNS server is the inbound IP of the hub resolver. |
| **Register** the spoke's VMs, such as `corpex-vm-001.polandcentral.azure.local` | An autoregistration link | Azure adds an A record for each VM's primary network interface, and removes it when the VM is stopped or deleted. |

You don't link anything for each resource. A link connects a network to a zone. Private endpoints get their records from the `Deploy-Private-DNS-Zones` policy, and new VMs register on their own.

**Links or resolver.** Inside Azure, both give the same result, and links are free. Only the resolver works for VPN users, offices, and on-premises servers, which can't reach Azure's default DNS. Switch to `resolver` with the first VPN gateway or ExpressRoute connection:

1. Set `enable_private_dns_resolver = true` in `20-connectivity`, and apply it.
2. Set `spoke_dns_mode = "resolver"` in the landing zone, and apply. The plan removes the zone links and sets the DNS server.
3. Restart the spoke's VMs.

CAF recommends the resolver from the start: "All Azure virtual networks use the DNS private resolver that's hosted in the hub virtual network." See [Private Link and DNS integration at scale](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/private-link-and-dns-integration-at-scale). Starting with links is this project's deviation, recorded in [ADR 0009](../../docs/adr/0009-spoke-dns-links-first.md).

**When the hub gets a new zone,** for example after an ALZ library upgrade, re-apply every landing zone to link it. Compare the `hub_dns_zone_link_count` output with the number of zones in the hub, minus the VM zone.

Keep these limits in mind. See [Azure DNS limits](https://learn.microsoft.com/azure/azure-resource-manager/management/azure-subscription-service-limits):

- A zone allows 1,000 links, so links work for up to about 1,000 spokes.
- A network can use autoregistration with only one zone.
- A zone allows 100 autoregistration links, so one regional VM zone serves up to 100 spokes.

After you change the spoke's DNS servers, restart its VMs. Microsoft's docs say: "VMs and other resources inheriting DNS servers continue to use their current DNS settings until they're restarted." See [Change DNS servers](https://learn.microsoft.com/azure/virtual-network/manage-virtual-network).

## Usage

```hcl
module "vending" {
  source = "../../modules/subscription-vending"

  workload_subscription_id     = var.workload_subscription_id
  connectivity_subscription_id = var.connectivity_subscription_id

  workload    = "billing"
  location    = "polandcentral"
  environment = "prod"
  instance    = "001"
  owner       = "platform-team"

  address_space = "10.0.5.0/24"
  subnets = {
    app  = { netnum = 0 }
    data = { netnum = 1 }
  }

  route_internet_through_hub_firewall = true
}
```

## Tests

The tests plan the module with mocked providers and a fake hub. They need no Azure sign-in and cost nothing.

```bash
cd modules/subscription-vending
terraform init
terraform test
```

They check the names that `examples/demo/workloads/` layers depend on, the hub names that `20-connectivity` builds, the routes, both DNS modes, and the input validation.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| azapi | >= 2.12 |
| modtm | >= 0.3 |
| random | >= 3.5 |

## Providers

| Name | Version |
| ---- | ------- |
| azapi | 2.14.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| hub\_naming | ../naming | n/a |
| landing\_zone | Azure/avm-ptn-alz-sub-vending/azure | 0.3.4 |
| naming | ../naming | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource.hub_dns_zone_links](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) | resource |
| [azapi_resource.vm_dns_registration_link](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) | resource |
| [azapi_resource.hub_dns_resolver_inbound](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.hub_firewall](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.hub_virtual_network](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.vm_dns_zone](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource_list.hub_dns_zones](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource_list) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| address\_space | IP range of the spoke network. It must sit inside the hub's address\_space in 20-connectivity, outside the hub's first /22, and must not overlap any other spoke. | `string` | n/a | yes |
| connectivity\_subscription\_id | ID of the connectivity subscription that holds the hub network. The module creates the hub side of the peering and the DNS zone links there. | `string` | n/a | yes |
| environment | Environment component of the spoke's resource names. | `string` | n/a | yes |
| instance | Three-digit instance component of the spoke's resource names. | `string` | n/a | yes |
| location | Azure region for the spoke network, for example, polandcentral. Use the hub's region: peering across regions costs more. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| workload | Workload component of resource names, for example, corp-example. Workload layers use the same value to find this spoke. | `string` | n/a | yes |
| workload\_subscription\_id | ID of the workload subscription for this landing zone. 30-governance places it in its management group through landing\_zone\_subscriptions. Apply that first. | `string` | n/a | yes |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| enable\_vm\_dns\_registration | Link the spoke to the hub's autoregistration zone, so its VMs get DNS names such as <computer-name>.<location>.azure.local. Links are free. A zone allows 100 autoregistration links. | `bool` | `true` | no |
| hub | Where to find the hub that 20-connectivity builds. The hub is in the spoke's region. Leave a name null to build it from modules/naming with the hub's environment and instance, which is right unless you renamed the hub. | ```object({ environment = optional(string, "prod") instance = optional(string, "001") resource_group_name = optional(string) virtual_network_name = optional(string) dns_resource_group_name = optional(string) firewall_name = optional(string) dns_resolver_name = optional(string) vm_dns_zone_name = optional(string) })``` | `{}` | no |
| route\_internet\_through\_hub\_firewall | Send every subnet's internet traffic (0.0.0.0/0) to Azure Firewall in the hub. That's the only way out to the internet, because the subnets have no default outbound access. Turn on enable\_firewall in 20-connectivity first: the plan fails if the firewall doesn't exist. See docs/adr/0010. | `bool` | `false` | no |
| spoke\_dns\_mode | How the spoke resolves the hub's private DNS zones. links: link the spoke to every hub zone; free, but only Azure resources can use it. resolver: use the hub's DNS Private Resolver as the spoke's DNS server; needed when VPN users or offices must resolve private endpoints, and needs enable\_private\_dns\_resolver in 20-connectivity. Restart VMs after a change. See docs/adr/0009. | `string` | `"links"` | no |
| subnets | Subnets of the spoke, keyed by the name part, for example, app becomes snet-<workload>-app-<suffix>. Each subnet gets its own network security group and, when route\_internet\_through\_hub\_firewall is true, its own route table. netnum picks the block: 0 is the first /prefix\_length block of address\_space, 1 the next. Changing a key or netnum re-creates the subnet. | ```map(object({ netnum = number prefix_length = optional(number, 26) }))``` | ```{ "app": { "netnum": 0 } }``` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |
| use\_hub\_gateway | Send traffic for on-premises networks through the hub's VPN or ExpressRoute gateway. Set it to true only after you turn on a gateway in 20-connectivity: Azure rejects the peering when the hub has no gateway. | `bool` | `false` | no |
| vpn\_client\_address\_pool | IP range of the hub's point-to-site VPN clients, from the vpn\_client\_address\_pool output of 20-connectivity. Set it when route\_internet\_through\_hub\_firewall is true, so replies to VPN users go straight to the VPN gateway instead of the firewall. Needs use\_hub\_gateway = true. See docs/adr/0011. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| dns\_servers | DNS servers of the spoke. The inbound IP of the hub resolver, or empty for Azure's default DNS. |
| hub\_dns\_zone\_link\_count | Number of hub zones this spoke links to, besides the VM zone. Compare it with the zone count in the hub. 0 in resolver mode. |
| network\_security\_group\_ids | Resource IDs of the subnets' network security groups, keyed like the subnets input. |
| resource\_group\_name | Name of the resource group that holds the spoke network. |
| spoke\_dns\_mode | How the spoke resolves the hub's private DNS zones: links or resolver. |
| subnet\_address\_prefixes | Address ranges of the spoke's subnets, keyed like the subnets input. |
| subnet\_ids | Resource IDs of the spoke's subnets, keyed like the subnets input. |
| subnet\_names | Names of the spoke's subnets, keyed like the subnets input. |
| virtual\_network\_id | Resource ID of the spoke network. |
| virtual\_network\_name | Name of the spoke network. |
| vm\_dns\_zone\_name | Zone that VMs in this spoke register in. Null when enable\_vm\_dns\_registration is false. |
<!-- END_TF_DOCS -->
