# corp-example landing zone

This landing zone prepares a workload subscription in `alz-corp` for a private workload. It creates a spoke network peered to the hub, with one app subnet behind a network security group. The platform team owns it. The workload team deploys into it from [`workloads/corp-example-vm`](../../workloads/corp-example-vm/).

It calls [`modules/hub-lookup`](../../../../modules/hub-lookup/) to find the hub's features, and then [`modules/subscription-vending`](../../../../modules/subscription-vending/), which wraps the AVM module [`Azure/avm-ptn-alz-sub-vending`](https://registry.terraform.io/modules/Azure/avm-ptn-alz-sub-vending/azure/0.3.4). The module holds the hub integration that every spoke shares: peering, name resolution, internet egress, names, and tags. This folder only says how the corp example differs. See [ADR 0008](../../../../docs/adr/0008-landing-zones-before-vending.md) and [ADR 0012](../../../../docs/adr/0012-spoke-module.md).

## What it creates

| Resource | Name | Notes |
|---|---|---|
| Resource groups | `rg-corp-example-network-prod-plc-001` and `NetworkWatcherRG` | |
| Virtual network | `vnet-corp-example-prod-plc-001` | Address space `10.0.4.0/24`. |
| App subnet | `snet-corp-example-app-prod-plc-001` | `10.0.4.0/26`, for workload VMs. No internet access until you turn on egress. |
| Network security group | `nsg-corp-example-app-prod-plc-001` | On the app subnet. |
| Route table | `rt-corp-example-app-prod-plc-001` | Only when the hub has a firewall, and `route_internet_through_hub_firewall` isn't `false`. |
| Peerings | `peer-corp-example-to-hub-prod-plc-001` and `peer-hub-to-corp-example-prod-plc-001` | The hub side is in the **connectivity subscription**. |
| Private DNS zone links | `vnetlink-corp-example-prod-plc-001` | In each hub zone, and in `polandcentral.azure.local` with autoregistration. In the **connectivity subscription**. |

For why each resource exists, see [What it creates](../../../../modules/subscription-vending/README.md#what-it-creates) in the module.

## Cost

The resources are free, but peering traffic and DNS queries cost a little. See [Cost](../../../../modules/subscription-vending/README.md#cost) in the module.

## Platform team and workload team

CAF splits a landing zone between two teams. The platform team creates the subscription, places it, and builds its network and the peering to the hub. The workload team deploys its resources into it. See [Subscription vending](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/subscription-vending).

This repository follows the split with separate folders and states. `30-governance` places the subscription, this folder builds the network, and `workloads/corp-example-vm` builds the VM. A mistake in the VM layer can't touch the peering.

## The spoke follows the hub

You switch hub features only in `20-connectivity`. On each plan, this landing zone looks up what the hub has, and uses it:

| Hub has | The spoke | To opt out |
|---|---|---|
| Azure Firewall (`enable_firewall`) | Routes the app subnet's internet traffic through the firewall | `route_internet_through_hub_firewall = false` |
| A VPN or ExpressRoute gateway | Uses it through the peering. With the firewall route, it also sends replies to VPN clients straight to the gateway | `use_hub_gateway = false` |
| DNS Private Resolver (`enable_private_dns_resolver`) | Uses the resolver as its DNS server, instead of zone links | `spoke_dns_mode = "links"` |

The `hub_features` output shows what the spoke found and what it uses. To turn a hub gateway off, set `use_hub_gateway = false` here and apply it first. See [Turn a hub feature on or off](../../../../docs/deploy.md#turn-a-hub-feature-on-or-off) and [ADR 0023](../../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

The module README explains each feature: [Internet access](../../../../modules/subscription-vending/README.md#internet-access), [Peering and gateways](../../../../modules/subscription-vending/README.md#peering-and-gateways), and [Name resolution](../../../../modules/subscription-vending/README.md#name-resolution).

## Common changes

- **More subnets:** add a key to `subnets` in `main.tf`. See [Subnets](../../../../modules/subscription-vending/README.md#subnets).

## Add another landing zone

1. Copy this folder to `landing-zones/<name>/`, without `.terraform/`, state, or plan files.
2. In `terraform.tfvars`, set `workload` to the new name, and set an `address_space` that doesn't overlap any other spoke.
3. Change `subnets` in `main.tf` if the workload needs a different layout.
4. Add the subscription to `landing_zone_subscriptions` in `30-governance`, and apply that layer.
5. Run the [usage](#usage) steps in the new folder.

## Prerequisites

- Terraform 1.10 or later. The vending module needs it.
- `20-connectivity` deployed. The module looks up the hub by name.
- Write access to `rg-hub-dns-prod-plc-001`, for example, the Private DNS Zone Contributor role, to create the zone links.
- Only when you force `spoke_dns_mode = "resolver"`: `enable_private_dns_resolver = true` in `20-connectivity`. The module looks up the inbound endpoint of the resolver, so the plan fails early with "not found" if it's missing.
- The subscription placed in `alz-corp`: add it to `landing_zone_subscriptions` in `30-governance`, and apply that layer first.
- Network Contributor on the hub network, to create the hub side of the peering. Contributor on the workload subscription.

## Usage

1. Copy the example variables file, and fill in your values. The tenant and subscription IDs go in the shared file, `examples/demo/shared.tfvars`, so copy `shared.tfvars.example` there first if you haven't yet. See [ADR 0023](../../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

   ```bash
   cd examples/demo/landing-zones/corp-example
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init "-backend-config=../../backend.hcl"
   terraform fmt -recursive
   terraform validate
   terraform plan "-var-file=../../shared.tfvars" -out tfplan
   ```

3. Review the plan. Check that the hub-side peering and the DNS zone links are the only changes in the connectivity subscription. Then apply it:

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

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| hub | ../../../../modules/hub-lookup | n/a |
| vending | ../../../../modules/subscription-vending | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| connectivity\_subscription\_id | ID of the connectivity subscription that holds the hub network. This layer creates the hub side of the peering and the DNS zone links there. | `string` | n/a | yes |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| workload\_subscription\_id | ID of the workload subscription for this landing zone, in lowercase. 30-governance places it in alz-corp through landing\_zone\_subscriptions. Apply that first. | `string` | n/a | yes |
| address\_space | IP range of the spoke network, /26 or larger. It must sit inside the hub's address\_space in 20-connectivity, outside the hub's first /22, and must not overlap any other spoke. The app subnet takes the first /26. | `string` | `"10.0.4.0/24"` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| enable\_vm\_dns\_registration | Link the spoke to the hub's autoregistration zone, so its VMs get DNS names such as <computer-name>.polandcentral.azure.local. Links are free. A zone allows 100 autoregistration links. | `bool` | `true` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the spoke network, for example, polandcentral. Use the hub's region: peering across regions costs more. | `string` | `"polandcentral"` | no |
| route\_internet\_through\_hub\_firewall | Send the app subnet's internet traffic (0.0.0.0/0) to Azure Firewall in the hub, when the hub has one. That's the only way out to the internet, because the subnet has no default outbound access. Set it to false to keep the spoke offline even when the hub has a firewall. See docs/adr/0010. | `bool` | `true` | no |
| spoke\_dns\_mode | How the spoke resolves the hub's private DNS zones: auto (resolver when the hub has a DNS Private Resolver, otherwise links), links (free, Azure resources only), or resolver (needed for VPN users and offices). Restart VMs after a change. See docs/adr/0009. | `string` | `"auto"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |
| use\_hub\_gateway | Send traffic for VPN users and on-premises networks through the hub's VPN or ExpressRoute gateway, when the hub has one. The VPN client range comes from the hub gateway. Set it to false before you remove the hub gateway. See docs/adr/0011. | `bool` | `true` | no |
| workload | Workload component of resource names, for example, corp-example. workloads/ layers use the same value to find this spoke. | `string` | `"corp-example"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| app\_network\_security\_group\_id | Resource ID of the network security group on the app subnet. |
| app\_subnet\_id | Resource ID of the app subnet. workloads/ layers put their VMs here. |
| app\_subnet\_name | Name of the app subnet. |
| dns\_servers | DNS servers of the spoke. The inbound IP of the hub resolver, or empty for Azure's default DNS. |
| hub\_dns\_zone\_link\_count | Number of hub zones this spoke links to, besides the VM zone. Compare it with the zone count in the hub. 0 in resolver mode. |
| hub\_features | What the spoke found in the hub, and what it uses. Check it in the plan after you change a feature in 20-connectivity. |
| resource\_group\_name | Name of the resource group that holds the spoke network. |
| spoke\_dns\_mode | How the spoke resolves the hub's private DNS zones: links or resolver. |
| virtual\_network\_id | Resource ID of the spoke network. |
| virtual\_network\_name | Name of the spoke network. |
| vm\_dns\_zone\_name | Zone that VMs in this spoke register in. Null when enable\_vm\_dns\_registration is false. |
<!-- END_TF_DOCS -->
