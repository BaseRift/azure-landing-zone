# corp-example landing zone

This landing zone prepares a workload subscription in `alz-corp` for a private workload. It creates a spoke network peered to the hub, with one app subnet behind a network security group. The platform team owns it. The workload team deploys into it from [`workloads/corp-example-vm`](../../workloads/corp-example-vm/).

It's the hand-written stand-in for subscription vending. See [ADR 0008](../../docs/adr/0008-landing-zones-before-vending.md).

It wraps one AVM module: [`Azure/avm-ptn-alz-sub-vending`](https://registry.terraform.io/modules/Azure/avm-ptn-alz-sub-vending/azure/0.3.4), the module CAF subscription vending is built on. It uses the module on an existing subscription, so it doesn't create a subscription or move one.

## What it creates

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-corp-example-network-prod-plc-001` | Holds the spoke network and its network security group. |
| Resource group | `NetworkWatcherRG` | Azure creates this group for Network Watcher with the first network in a region. The module recommends managing it, so it gets tags. |
| Virtual network | `vnet-corp-example-prod-plc-001` | The spoke, with address space `10.0.4.0/24`. |
| App subnet | `snet-corp-example-app-prod-plc-001` | `10.0.4.0/26`, for workload VMs. No internet access. |
| Network security group | `nsg-corp-example-app-prod-plc-001` | On the app subnet. The `Deny-Subnet-Without-Nsg` policy requires one. |
| Peering | `peer-corp-example-to-hub-prod-plc-001` | Spoke to hub. |
| Peering | `peer-hub-to-corp-example-prod-plc-001` | Hub to spoke, created in the **connectivity subscription**. |
| Private DNS zone links | `vnetlink-corp-example-prod-plc-001`, in each of the 89 `privatelink.*` zones | The spoke resolves private endpoints through the hub's zones. Created in the hub's DNS resource group, in the **connectivity subscription**. Only when `spoke_dns_mode = "links"`, the default. |
| Private DNS zone link | `vnetlink-corp-example-prod-plc-001`, in `polandcentral.azure.local` | With autoregistration, so the spoke's VMs get DNS names. Set by `enable_vm_dns_registration`. |
| DNS servers on the spoke | Azure's default DNS, or the inbound IP of the hub resolver | The resolver IP only when `spoke_dns_mode = "resolver"`. |
| Resource providers | `Microsoft.Compute`, `Microsoft.DevTestLab`, `Microsoft.Network`, `microsoft.insights`, `Microsoft.Security` | Registered on the subscription, with the `EncryptionAtHost` feature, so workloads and policies can deploy. |

## Cost

Everything here is free. Virtual networks, subnets, network security groups, and resource groups have no charge. Private DNS zone links have no meter in the [Azure retail prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices), so the 90 links are free too. DNS queries cost USD 0.40 per million. If you switch to `spoke_dns_mode = "resolver"`, the hub's resolver costs USD 180 a month. See the [`20-connectivity` README](../../platform/20-connectivity/README.md#cost). Peering within one region is billed per GB of data that crosses it, in both directions. See [Virtual network pricing](https://azure.microsoft.com/pricing/details/virtual-network/).

## Key concepts

### Platform team and workload team

CAF splits a landing zone between two teams. The platform team creates the subscription, places it, and builds its network and the peering to the hub. The workload team deploys its resources into it. See [Subscription vending](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/subscription-vending).

This repository follows the split with separate folders and states. `30-governance` places the subscription, this folder builds the network, and `workloads/corp-example-vm` builds the VM. A mistake in the VM layer can't touch the peering.

### Internet access

The app subnet has `default_outbound_access_enabled = false`, so by default nothing in the spoke can reach the internet. That's the safest default. But Windows needs outbound access for activation and Windows Update. See [Default outbound access](https://learn.microsoft.com/azure/virtual-network/ip-services/default-outbound-access).

In the [hub-spoke reference architecture](https://learn.microsoft.com/azure/architecture/networking/architecture/hub-spoke), "The firewall is the primary egress point for traffic from peered spoke virtual networks to the internet." To give the spoke internet access:

1. In `20-connectivity`, set `enable_firewall = true`, and apply.
2. In this folder, set `route_internet_through_hub_firewall = true`, and apply.

The second step adds a route table, `rt-corp-example-app-prod-plc-001`, to the app subnet. Its one route sends `0.0.0.0/0` to the firewall's private IP. This layer looks up the IP by the firewall's name, `hub_firewall_name`, so the plan fails if the firewall doesn't exist yet. The firewall allows web traffic and Windows activation. See [Internet egress](../../platform/20-connectivity/README.md#internet-egress).

Bastion, DNS, and anything else in the hub still work, because Azure picks the most specific route. The peering adds routes for the hub's range, which beat `0.0.0.0/0`, so that traffic goes direct and returns the same way. The route table turns off BGP route propagation, so a VPN or ExpressRoute gateway can't add routes that skip the firewall. See [Virtual network traffic routing](https://learn.microsoft.com/azure/virtual-network/virtual-networks-udr-overview).

There's one exception, for point-to-site VPN users. Without a route for their IPs, replies to them follow `0.0.0.0/0` to the firewall, which drops them because it never saw the request. Set `vpn_client_address_pool` to the `vpn_client_address_pool` output of `20-connectivity`, and the route table gets a second route that sends those replies straight to the hub's VPN gateway. VPN traffic to the spoke skips the firewall. See [ADR 0011](../../docs/adr/0011-point-to-site-vpn-with-entra-id.md).

### Peering and gateways

The module sets `use_remote_gateways` on the spoke side and `allow_gateway_transit` on the hub side to `true` by default. Azure rejects those settings while the hub has no VPN or ExpressRoute gateway. This layer ties both to `use_hub_gateway`, which defaults to `false`. Set it to `true` after the hub gateway exists, so point-to-site VPN users can reach the spoke. The app subnet's network security group needs no new rule: its default `AllowVnetInBound` rule uses the `VirtualNetwork` service tag, which includes the VPN client range.

### Name resolution

Private DNS zones answer only in the networks linked to them, and peering doesn't change that. The hub's zones are linked only to the hub. So this spoke needs two things, and they solve different problems:

| Need | Solved by | How |
|---|---|---|
| **Look up** private endpoints, such as `mystorage.privatelink.blob.core.windows.net` | `spoke_dns_mode` | `links`, the default: the spoke links to every hub zone and keeps Azure's default DNS. `resolver`: the spoke's DNS server is the inbound IP of the hub resolver. |
| **Register** this spoke's VMs, such as `corpex-vm-001.polandcentral.azure.local` | An autoregistration link | Azure adds an A record for each VM's primary network interface, and removes it when the VM is stopped or deleted. |

You don't link anything for each resource. A link connects a network to a zone. Private endpoints get their records from the `Deploy-Private-DNS-Zones` policy, and new VMs register on their own.

**Links or resolver.** Inside Azure, both give the same result, and links are free. Only the resolver works for VPN users, offices, and on-premises servers, which can't reach Azure's default DNS. Switch to `resolver` with the first VPN gateway or ExpressRoute connection:

1. Set `enable_private_dns_resolver = true` in `20-connectivity`, and apply it.
2. Set `spoke_dns_mode = "resolver"` here, and apply. The plan removes the zone links and sets the DNS server.
3. Restart the spoke's VMs.

CAF recommends the resolver from the start: "All Azure virtual networks use the DNS private resolver that's hosted in the hub virtual network." See [Private Link and DNS integration at scale](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/private-link-and-dns-integration-at-scale). Starting with links is this project's deviation, recorded in [ADR 0009](../../docs/adr/0009-spoke-dns-links-first.md).

**When the hub gets a new zone,** for example after an ALZ library upgrade, re-apply this layer to link it. Compare the `hub_dns_zone_link_count` output with the number of zones in the hub, minus the VM zone.

Keep these limits in mind. See [Azure DNS limits](https://learn.microsoft.com/azure/azure-resource-manager/management/azure-subscription-service-limits):

- A zone allows 1,000 links, so links work for up to about 1,000 spokes.
- A network can use autoregistration with only one zone.
- A zone allows 100 autoregistration links, so one regional VM zone serves up to 100 spokes.

After you change the spoke's DNS servers, restart its VMs. Microsoft's docs say: "VMs and other resources inheriting DNS servers continue to use their current DNS settings until they're restarted." See [Change DNS servers](https://learn.microsoft.com/azure/virtual-network/manage-virtual-network).

## Prerequisites

- Terraform 1.10 or later. The vending module needs it.
- `20-connectivity` deployed. This layer looks up the hub by name.
- Write access to `rg-hub-dns-prod-plc-001`, for example, the Private DNS Zone Contributor role, to create the zone links.
- Only for `spoke_dns_mode = "resolver"`: `enable_private_dns_resolver = true` in `20-connectivity`. This layer looks up the inbound endpoint of the resolver, so the plan fails early with "not found" if it's missing.
- The subscription placed in `alz-corp`: add it to `landing_zone_subscriptions` in `30-governance`, and apply that layer first.
- Network Contributor on the hub network, to create the hub side of the peering. Contributor on the workload subscription.

## Usage

1. Copy the example variables file, and fill in your values:

   ```bash
   cd landing-zones/corp-example
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan -out tfplan
   ```

3. Review the plan. Check that the hub-side peering and the DNS zone link are the only changes in the connectivity subscription. Then apply it:

   ```bash
   terraform apply tfplan
   ```

4. Check that both sides of the peering are connected:

   ```bash
   az network vnet peering list -g rg-corp-example-network-prod-plc-001 --vnet-name vnet-corp-example-prod-plc-001 --query "[].{name:name, state:peeringState}" -o table
   ```

   The state is `Connected`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.10 |
| azapi | ~> 2.12 |
| modtm | ~> 0.3 |
| random | ~> 3.5 |

## Providers

| Name | Version |
| ---- | ------- |
| azapi | 2.14.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| landing\_zone | Azure/avm-ptn-alz-sub-vending/azure | 0.3.4 |
| naming | ../../modules/naming | n/a |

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
| connectivity\_subscription\_id | ID of the connectivity subscription that holds the hub network. This layer creates the hub side of the peering there. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| workload\_subscription\_id | ID of the workload subscription for this landing zone. 30-governance places it in alz-corp through landing\_zone\_subscriptions. Apply that first. | `string` | n/a | yes |
| address\_space | IP range of the spoke network. It must sit inside the hub's address\_space in 20-connectivity, outside the hub's first /22, and must not overlap any other spoke. The app subnet takes the first quarter. | `string` | `"10.0.4.0/24"` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| enable\_vm\_dns\_registration | Link the spoke to the hub's autoregistration zone, so its VMs get DNS names such as <computer-name>.polandcentral.azure.local. Links are free. A zone allows 100 autoregistration links. | `bool` | `true` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| hub\_dns\_resolver\_name | Name of the DNS Private Resolver in the hub. Used only when spoke\_dns\_mode is resolver. 20-connectivity creates it when enable\_private\_dns\_resolver is true. | `string` | `"dnspr-hub-prod-plc-001"` | no |
| hub\_dns\_resource\_group\_name | Name of the resource group that holds the hub's private DNS zones. 20-connectivity creates it. | `string` | `"rg-hub-dns-prod-plc-001"` | no |
| hub\_firewall\_name | Name of Azure Firewall in the hub. Used only when route\_internet\_through\_hub\_firewall is true. 20-connectivity creates it when enable\_firewall is true. | `string` | `"afw-hub-prod-plc-001"` | no |
| hub\_resource\_group\_name | Name of the resource group that holds the hub network. 20-connectivity creates it. | `string` | `"rg-hub-prod-plc-001"` | no |
| hub\_virtual\_network\_name | Name of the hub network to peer with. 20-connectivity creates it. | `string` | `"vnet-hub-prod-plc-001"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the spoke network, for example, polandcentral. Use the hub's region: peering across regions costs more. | `string` | `"polandcentral"` | no |
| route\_internet\_through\_hub\_firewall | Send the app subnet's internet traffic (0.0.0.0/0) to Azure Firewall in the hub. That's the only way out to the internet, because the subnet has no default outbound access. Turn on enable\_firewall in 20-connectivity first: the plan fails if the firewall doesn't exist. See docs/adr/0010. | `bool` | `false` | no |
| spoke\_dns\_mode | How the spoke resolves the hub's private DNS zones. links: link the spoke to every hub zone; free, but only Azure resources can use it. resolver: use the hub's DNS Private Resolver as the spoke's DNS server; needed when VPN users or offices must resolve private endpoints, and needs enable\_private\_dns\_resolver in 20-connectivity. Restart VMs after a change. See docs/adr/0009. | `string` | `"links"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |
| use\_hub\_gateway | Send traffic for on-premises networks through the hub's VPN or ExpressRoute gateway. Set it to true only after you turn on a gateway in 20-connectivity: Azure rejects the peering when the hub has no gateway. | `bool` | `false` | no |
| vm\_dns\_zone\_name | Name of the hub's autoregistration zone for VMs. The hub module names it <location>.azure.local. | `string` | `"polandcentral.azure.local"` | no |
| vpn\_client\_address\_pool | IP range of the hub's point-to-site VPN clients, from the vpn\_client\_address\_pool output of 20-connectivity. Set it when route\_internet\_through\_hub\_firewall is true, so replies to VPN users go straight to the VPN gateway instead of the firewall. Needs use\_hub\_gateway = true. See docs/adr/0011. | `string` | `null` | no |
| workload | Workload component of resource names, for example, corp-example. workloads/ layers use the same value to find this spoke. | `string` | `"corp-example"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| app\_network\_security\_group\_id | Resource ID of the network security group on the app subnet. |
| app\_subnet\_id | Resource ID of the app subnet. workloads/ layers put their VMs here. |
| app\_subnet\_name | Name of the app subnet. |
| dns\_servers | DNS servers of the spoke. The inbound IP of the hub resolver, or empty for Azure's default DNS. |
| hub\_dns\_zone\_link\_count | Number of hub zones this spoke links to, besides the VM zone. Compare it with the zone count in the hub. 0 in resolver mode. |
| resource\_group\_name | Name of the resource group that holds the spoke network. |
| spoke\_dns\_mode | How the spoke resolves the hub's private DNS zones: links or resolver. |
| virtual\_network\_id | Resource ID of the spoke network. |
| virtual\_network\_name | Name of the spoke network. |
| vm\_dns\_zone\_name | Zone that VMs in this spoke register in. Null when enable\_vm\_dns\_registration is false. |
<!-- END_TF_DOCS -->
