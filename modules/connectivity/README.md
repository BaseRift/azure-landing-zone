# connectivity

This module creates the hub network that workload networks (spokes) connect to, and the private Domain Name System (DNS) zones that every private endpoint registers in. It's the `20-connectivity` platform layer. Call it from a root module that you deploy second, before `30-governance`, because governance's `Deploy-Private-DNS-Zones` policy needs these zones. Governance then places the connectivity subscription in the `alz-connectivity` management group, and its `Deploy-Diag-LogsCat` policy sends the hub's resource logs to the workspace that `10-management` creates. See [ADR 0004](../../docs/adr/0004-governance-last.md).

It wraps these AVM modules:

- [`Azure/avm-res-resources-resourcegroup`](https://registry.terraform.io/modules/Azure/avm-res-resources-resourcegroup/azurerm/0.5.0) for the resource groups.
- [`Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet`](https://registry.terraform.io/modules/Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm/0.18.4) for the hub network and everything in it. The [ALZ accelerator](https://azure.github.io/Azure-Landing-Zones/accelerator/) uses the same module.
- The `rule_collection_groups` submodule of [`Azure/avm-res-network-firewallpolicy`](https://registry.terraform.io/modules/Azure/avm-res-network-firewallpolicy/azurerm/0.4.0) for the firewall's egress rules.
- [`Azure/avm-res-network-applicationgateway`](https://registry.terraform.io/modules/Azure/avm-res-network-applicationgateway/azurerm/0.6.0) for Application Gateway and its public IP, behind `enable_application_gateway`.
- [`Azure/avm-res-network-networksecuritygroup`](https://registry.terraform.io/modules/Azure/avm-res-network-networksecuritygroup/azurerm/0.7.0) for the gateway subnet's NSG.
- [`Azure/avm-res-network-applicationgatewaywebapplicationfirewallpolicy`](https://registry.terraform.io/modules/Azure/avm-res-network-applicationgatewaywebapplicationfirewallpolicy/azurerm/0.3.0) for the WAF policy, only with `application_gateway_sku = "WAF_v2"`.

## What it creates

With the default settings, it creates:

| Resource | Name | Why |
|---|---|---|
| Resource group | `rg-hub-prod-plc-001` | Holds the hub network and the optional firewall, Bastion, and gateways. |
| Resource group | `rg-hub-dns-prod-plc-001` | Holds the private DNS zones, so the `Deploy-Private-DNS-Zones` policy has one place to point at. |
| Virtual network | `vnet-hub-prod-plc-001` | The hub, with address space `10.0.0.0/22`. It has no subnets until you turn on a feature that needs one. |
| Private DNS zones | `privatelink.*`, about 90 | One zone for each Azure Private Link service, each linked to the hub. |
| Private DNS zone | `polandcentral.azure.local` | Virtual machines in the hub register their names here automatically. |

### Optional features

Each feature sits behind a flag. They all default to `false`, except the private DNS zones.

| Flag | Creates | Hub subnet |
|---|---|---|
| `enable_private_dns_zones` | The Private Link DNS zones and the autoregistration zone. Default `true`. | None |
| `enable_firewall` | Azure Firewall, a firewall policy with egress rules, two public IPs, and route tables. `firewall_sku_tier` picks the tier, `Basic` by default. See [Internet egress](#internet-egress). | `AzureFirewallSubnet`, /26, and `AzureFirewallManagementSubnet`, /26, for Basic |
| `enable_bastion` | Azure Bastion and a public IP. `bastion_sku` picks the SKU, `Basic` by default. | `AzureBastionSubnet`, /26 |
| `enable_vpn_gateway` | A zone-redundant VPN gateway, `VpnGw1AZ`, active-standby with one public IP. See [ADR 0011](../../docs/adr/0011-point-to-site-vpn-with-entra-id.md). | `GatewaySubnet`, /27 |
| `enable_vpn_point_to_site` | Point-to-site VPN on that gateway: users connect from their own devices with the Azure VPN Client and sign in with Microsoft Entra ID. Needs `enable_vpn_gateway`. Clients get IPs from `vpn_client_address_pool`, `172.16.200.0/24` by default. See [Point-to-site access](#point-to-site-access). | None, it uses `GatewaySubnet` |
| `enable_expressroute_gateway` | A zone-redundant ExpressRoute gateway, `ErGw1AZ`. You also need an ExpressRoute circuit. | `GatewaySubnet`, /27 |
| `enable_ddos_protection` | An Azure DDoS Network Protection plan, attached to the hub. | None |
| `enable_application_gateway` | Application Gateway v2, `agw-hub-prod-plc-001`, with a public IP and an NSG on its subnet. It publishes the apps in `application_gateway_sites` on HTTP port 80. `application_gateway_sku` picks `Standard_v2`, the default, or `WAF_v2`. See [Inbound web traffic](#inbound-web-traffic). | `snet-agw-hub-prod-plc-001`, /24, the second /24 of the hub |
| `enable_private_dns_resolver` | Azure DNS Private Resolver with one inbound endpoint, named `dns`, with a static IP. Turn it on when VPN users, offices, or on-premises networks must resolve private endpoints, and set `spoke_dns_mode = "resolver"` in each landing zone. Until then, spokes link to the zones for free. See [ADR 0009](../../docs/adr/0009-spoke-dns-links-first.md). | `dns-resolver`, /28 |

The module calculates each subnet's range from the hub's /22, so you don't have to plan them by hand. Its subnets all fit in the first /24. The gateway subnet is this module's own, so it takes the second /24.

### Internet egress

Spokes have no default outbound access, so the hub firewall is their only way to the internet. A firewall policy without rules denies all traffic, so this module adds one rule collection group, `rcg-egress`, when `enable_firewall` is `true`:

| Rule collection | Type | Allows |
|---|---|---|
| `allow-windows-activation` | Network | TCP 1688 to `20.118.99.224` and `40.83.235.53`, the IPs of `azkms.core.windows.net`. See [Custom routes for KMS activation](https://learn.microsoft.com/troubleshoot/azure/virtual-machines/windows/custom-routes-enable-kms-activation). |
| `allow-web` | Application | HTTP and HTTPS to any FQDN |

Both rules allow traffic from `address_space`, so they cover every spoke in the region. The firewall logs every flow, but doesn't filter destinations yet. To build an allowlist, replace `*` in `allow-web` with the FQDNs or FQDN tags a customer needs.

Basic has no DNS proxy, so network rules can't use FQDNs. That's why the activation rule uses IPs. See [Azure Firewall features by SKU](https://learn.microsoft.com/azure/firewall/features-by-sku).

Each spoke gets its own route table. In `examples/demo/`, landing zones find the firewall with [`hub-lookup`](../hub-lookup/) and route through it once it exists, unless they set `route_internet_through_hub_firewall = false`. See [ADR 0010](../../docs/adr/0010-egress-through-hub-firewall.md) and [ADR 0023](../../docs/adr/0023-hub-lookup-and-shared-settings.md).

### Point-to-site access

Point-to-site (P2S) VPN lets you reach private IPs in the hub and in peered spokes from your own device, for example, to connect to a VM with RDP. Users sign in with their Microsoft Entra ID account, so Conditional Access and multifactor authentication apply, and there are no certificates to manage. The gateway uses the Microsoft-registered Azure VPN Client app, so you don't register an app or grant admin consent. See [Configure P2S VPN Gateway for Microsoft Entra ID authentication](https://learn.microsoft.com/azure/vpn-gateway/point-to-site-entra-gateway).

To turn it on and connect:

1. In your root's `terraform.tfvars`, set `enable_vpn_gateway = true` and `enable_vpn_point_to_site = true`.
2. Plan and apply. The gateway takes 30 to 45 minutes to create.
3. Plan and apply the landing zones. In `examples/demo/`, they find the gateway and its VPN client range with [`hub-lookup`](../hub-lookup/), so they need no change. A caller of `subscription-vending` without `hub-lookup` sets `use_hub_gateway = true`, and `vpn_client_address_pool` to this module's output of the same name.
4. Download the VPN client profile. The command returns a link to a .zip file:

   ```bash
   az network vnet-gateway vpn-client generate --resource-group rg-hub-prod-plc-001 --name vgw-vpn-hub-prod-plc-001
   ```

5. Install the [Azure VPN Client](https://learn.microsoft.com/azure/vpn-gateway/point-to-site-entra-vpn-client-windows), and import `AzureVPN/azurevpnconfig.xml` from the .zip file.
6. Connect, sign in with your Microsoft Entra ID account, and connect to a VM by its private IP.

Keep these points in mind:

- VPN clients use their own DNS, so they can't resolve the private DNS zones. Connect by IP, or turn on `enable_private_dns_resolver` and add its inbound IP to the profile. See [ADR 0009](../../docs/adr/0009-spoke-dns-links-first.md).
- Any user in the tenant can sign in to the VPN. Use Conditional Access to limit who can connect.
- `vpn_client_address_pool` mustn't overlap the hub, the spokes, or the home and office networks your users connect from.
- To turn the gateway off, first set `use_hub_gateway = false` in each landing zone and apply it. Azure can refuse to delete a gateway while peerings use it. See [Turn a hub feature on or off](../../docs/deploy.md#turn-a-hub-feature-on-or-off).

See [ADR 0011](../../docs/adr/0011-point-to-site-vpn-with-entra-id.md).

### Inbound web traffic

Application Gateway is a reverse proxy in the hub. It accepts web requests on its public IP, and opens its own connection to an app that stays private in a landing zone. One gateway serves every app you list in `application_gateway_sites`. See [ADR 0018](../../docs/adr/0018-shared-ingress-in-the-hub.md).

A request takes this path:

1. A browser connects to the gateway's public IP, `pip-agw-hub-prod-plc-001`, on HTTP port 80. The NSG on the gateway subnet allows it.
2. The gateway matches the request to a site by host name. A site with no `host_names` answers every request that no other site matches.
3. The gateway looks up the site's `backend_fqdn` from the hub. The hub is linked to the private DNS zones, so an App Service name resolves to the app's private endpoint, not its public IP.
4. The gateway connects to the private endpoint with HTTPS, over the hub-spoke peering. It replaces the host header with `backend_fqdn`, because App Service picks the app by it.
5. The reply takes the same path back. Spokes send only `0.0.0.0/0` to the firewall, so the reply follows the more specific peering route, and Azure Firewall doesn't see this traffic.

To publish an app:

1. Deploy the app with a private endpoint in a landing zone.
2. In your root's `terraform.tfvars`, set `enable_application_gateway = true`, and add a site:

   ```hcl
   application_gateway_sites = {
     shop = {
       backend_fqdn = "app-shop-prod-plc-001.azurewebsites.net"
     }
   }
   ```

3. Plan and apply.
4. Check that the back end is healthy:

   ```bash
   az network application-gateway show-backend-health -g rg-hub-prod-plc-001 -n agw-hub-prod-plc-001 --query "backendAddressPools[].backendHttpSettingsCollection[].servers[].{address:address, health:health}" -o table
   ```

5. Open `http://<application_gateway_public_ip_address>` in a browser. You see the app's page.
6. To use your own domain, add a DNS A record that points at `application_gateway_public_ip_address`, and add the name to the site's `host_names`.

Keep these points in mind:

- The listener is HTTP only, so traffic between the browser and the gateway isn't encrypted. Don't publish anything with sign-in or personal data until the HTTPS listener exists. The [roadmap](../../docs/roadmap.md) lists it.
- With `Standard_v2`, nothing filters attacks such as SQL injection. `application_gateway_sku = "WAF_v2"` adds a WAF policy in Prevention mode with the Microsoft default rule set 2.1.
- The gateway subnet has no route table. The firewall's route table would send `0.0.0.0/0` to the firewall, and Application Gateway v2 doesn't support that. See [Supported user-defined routes](https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure#supported-user-defined-routes).
- The gateway returns `502 Bad Gateway` while a site's back end is down or not deployed yet.
- The app sees the gateway's private IP as the client. The visitor's IP is in the `X-Forwarded-For` header.

## Cost

> [!WARNING]
> The ALZ module turns on the firewall, Bastion, both gateways, and the DDoS plan by default. This module sets every flag explicitly, so you get them only when you ask for them. Don't remove a flag from `main.tf`, or the module's default comes back.

With the default settings, you pay only for the private DNS zones: about USD 19 a month for 90 zones, plus a small charge for DNS queries. The virtual network and the resource groups are free. See [Azure DNS pricing](https://azure.microsoft.com/pricing/details/dns/).

Each optional feature adds a monthly charge, whether you send traffic through it:

| Feature | Rough cost | Pricing page |
|---|---|---|
| Azure DDoS Network Protection | About USD 3,000 a month, for up to 100 public IPs | [DDoS Protection pricing](https://azure.microsoft.com/pricing/details/ddos-protection/) |
| Azure Firewall | Basic: USD 0.395 an hour, about USD 288 a month, plus USD 0.065 per GB processed. Standard: USD 1.25 an hour, about USD 913 a month, plus USD 0.016 per GB. Premium: USD 1.75 an hour, about USD 1,278 a month, plus USD 0.016 per GB. Plus about USD 3.65 a month for each public IP: Basic needs two. Firewall logs also add Log Analytics ingestion, because the `Deploy-Diag-LogsCat` policy sends them to the central workspace. Prices for Poland Central from the Azure retail prices API, November 2026. | [Azure Firewall pricing](https://azure.microsoft.com/pricing/details/azure-firewall/) |
| Azure DNS Private Resolver, one inbound endpoint | USD 180 a month, plus USD 0.40 per million queries. No outbound endpoint (another USD 180) or forwarding ruleset (USD 2.50), because there's no on-premises DNS to forward to. Prices from the Azure retail prices API, November 2026. | [Azure DNS](https://azure.microsoft.com/pricing/details/dns/) |
| Azure Bastion | Basic: USD 0.19 an hour, about USD 139 a month. Standard: USD 0.29 an hour, about USD 212 a month. Premium: USD 0.45 an hour, about USD 329 a month. Plus about USD 3.65 a month for the public IP, and outbound data. Prices from the Azure retail prices API, November 2026. The API lists only Premium for Poland Central, so the Basic and Standard rates come from West Europe, where they match. | [Azure Bastion pricing](https://azure.microsoft.com/pricing/details/azure-bastion/) |
| VPN gateway, `VpnGw1AZ` | USD 0.21 an hour, about USD 153 a month, plus about USD 3.65 a month for its public IP: about USD 157 a month in total. Point-to-site adds USD 0.01 an hour for each connection, and the SKU includes some connections at no charge. Check the pricing page for how many. Prices for Poland Central from the Azure retail prices API, November 2026. | [VPN Gateway pricing](https://azure.microsoft.com/pricing/details/vpn-gateway/) |
| Application Gateway | Standard_v2: USD 0.20 an hour, about USD 146 a month, plus USD 0.008 an hour for each capacity unit. WAF_v2: USD 0.5148 an hour, about USD 376 a month, plus USD 0.0144 an hour for each capacity unit. Plus about USD 3.65 a month for the public IP. The gateway scales from 0 to `application_gateway_max_capacity` instances, and a light test load uses few capacity units. Gateway logs also add Log Analytics ingestion. Prices for Poland Central from the Azure retail prices API, December 2026. | [Application Gateway pricing](https://azure.microsoft.com/pricing/details/application-gateway/) |
| ExpressRoute gateway | From about one hundred to a few hundred USD a month, plus the ExpressRoute circuit | [ExpressRoute pricing](https://azure.microsoft.com/pricing/details/expressroute/) |

These figures are rough list prices at the time of writing. Check the pricing calculator for your region before you turn a feature on.

## Key concepts

### Hub and spoke

In a [hub-spoke network topology](https://learn.microsoft.com/azure/architecture/networking/architecture/hub-spoke), shared services sit in one central virtual network, the hub. Each workload gets its own virtual network, a spoke, which peers with the hub. Spokes don't peer with each other. Traffic between them goes through the hub, where a firewall can inspect it.

This module builds the hub. Each landing zone builds its own spoke and the peering, for example, [`landing-zones/corp-example`](../../examples/demo/landing-zones/corp-example/).

### Address space

`address_space` is the range for the hub and all spokes in the region: `10.0.0.0/16` by default. The hub takes the first /22, `10.0.0.0/22`. Spokes get later ranges in the same /16.

Pick the range before you deploy. Changing it later replaces the hub and breaks every peering. It must not overlap any network that you may connect later, such as an office, a data center, or another cloud. CAF recommends: "Plan for non-overlapping IP address spaces across Azure regions and on-premises locations in advance." See [Plan for IP addressing](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/plan-for-ip-addressing).

### Name resolution for private endpoints

When you create a private endpoint, for example, for a storage account, its name must resolve to the private IP instead of the public one. Azure does this through a private DNS zone, such as `privatelink.blob.core.windows.net`, linked to the network that does the lookup.

ALZ keeps one copy of each zone in the connectivity subscription, linked to the hub. The `Deploy-Private-DNS-Zones` policy in `alz-corp` then adds a DNS record to the right zone for each new private endpoint. `30-governance` deploys after this module, so the zones exist when it assigns the policy. See [ADR 0004](../../docs/adr/0004-governance-last.md). See [Private Link and DNS integration at scale](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/private-link-and-dns-integration-at-scale).

### Names

The module has its own default names, such as `vnet-hub-polandcentral-001`. This module overrides them with the [ADR 0001](../../docs/adr/0001-naming-convention.md) pattern and the [CAF abbreviations](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations). CAF has no abbreviation for a DDoS protection plan, so `ddos` is this project's choice.

The module fills the instance number itself, through a `${sequence}` placeholder. It starts at `instance` and counts up when it creates several resources of one type, as [ADR 0001](../../docs/adr/0001-naming-convention.md#instance) describes. For example, if a VPN gateway had two public IPs, they'd get `-001` and `-002`.

One name doesn't follow the pattern: the module names the ExpressRoute gateway's IP configuration `vnetGatewayConfig001`. It's a setting inside the gateway, not a resource of its own, so this module leaves it.

The module names the DNS zone links itself, for example, `vnet_link-azure_acr_registry-primary`. They're child resources of the zones, so this module keeps those names.

### Diagnostic settings

This module doesn't create diagnostic settings. The `Deploy-Diag-LogsCat` policy that `30-governance` assigns at `alz` adds them, and sends the logs to the central workspace, `log-management-prod-plc-001`. This is the ALZ design principle of [policy-driven governance](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-principles#policy-driven-governance). It's also why the hub module has no input for diagnostic settings. See [ADR 0007](../../docs/adr/0007-diagnostics-through-policy.md).

The policy is a `DeployIfNotExists` initiative. It adds a setting named `setByPolicy-LogAnalytics`, with the `allLogs` category group, to each supported resource:

| Resource | Diagnostic setting |
|---|---|
| Hub virtual network | Yes |
| Azure Firewall, Azure Bastion, VPN and ExpressRoute gateways, Application Gateway, and their public IPs | Yes, when you turn the feature on |
| Private DNS zones, DNS Private Resolver, DDoS protection plan | None. They have no resource logs. See [Supported resource logs](https://learn.microsoft.com/azure/azure-monitor/reference/logs-index). |

Keep these points in mind:

- This module deploys before `30-governance`, so the hub exists before the policy does. On a fresh deployment, the hub gets its setting from a remediation task that you run after governance. After that, the policy acts 10 minutes after Azure creates or updates a resource, by default. Logs from those first minutes don't reach the workspace. See [DeployIfNotExists evaluation](https://learn.microsoft.com/azure/governance/policy/concepts/effect-deploy-if-not-exists).
- A Terraform plan doesn't show the settings, because Terraform doesn't manage them. Check them after each apply that adds a resource. The [demo root](../../examples/demo/platform/20-connectivity/README.md#check-the-diagnostic-settings) shows how.
- Terraform doesn't remove them either. Azure deletes a resource's diagnostic settings together with the resource.

## Usage

Call the module from a root module that configures the `azurerm` and `azapi` providers for the connectivity subscription. [`examples/demo/platform/20-connectivity`](../../examples/demo/platform/20-connectivity/) is a complete root, with the deploy steps.

```hcl
module "connectivity" {
  source = "../../modules/connectivity"

  tenant_id = var.tenant_id
  owner     = "platform-team"

  # Set every cost flag explicitly. These are the defaults.
  enable_private_dns_zones    = true
  enable_firewall             = false
  enable_bastion              = false
  enable_vpn_gateway          = false
  enable_expressroute_gateway = false
  enable_ddos_protection      = false
  enable_private_dns_resolver = false
  enable_application_gateway  = false
  enable_telemetry            = false
}
```

To use a release from another repository, set `source` to `git::https://github.com/BaseRift/azure-landing-zone.git//modules/connectivity?ref=<tag>`. See [ADR 0019](../../docs/adr/0019-versioned-modules-and-demo-example.md).

The module needs Terraform 1.11 or later, because `avm-res-network-networksecuritygroup` needs it. The plan shows `Deprecated` warnings from inside the AVM modules. You can ignore them.

## Tests

`tests/unit.tftest.hcl` plans the module with mocked `azurerm` and `azapi` providers, so it needs no Azure sign-in. The `azapi` mock returns one region for the hub module's region lookup. The tests check the hub and firewall names that spokes look up, the DNS resource group that governance points at, the Application Gateway subnet and rule order, the tags, and the input validation. Run `terraform init` and `terraform test` in this folder.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.11 |
| azapi | >= 2.12 |
| azurerm | >= 4.36 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| application\_gateway | Azure/avm-res-network-applicationgateway/azurerm | 0.6.0 |
| application\_gateway\_nsg | Azure/avm-res-network-networksecuritygroup/azurerm | 0.7.0 |
| application\_gateway\_waf\_policy | Azure/avm-res-network-applicationgatewaywebapplicationfirewallpolicy/azurerm | 0.3.0 |
| firewall\_egress\_rules | Azure/avm-res-network-firewallpolicy/azurerm//modules/rule_collection_groups | 0.4.0 |
| hub | Azure/avm-ptn-alz-connectivity-hub-and-spoke-vnet/azurerm | 0.18.4 |
| naming | ../naming | n/a |
| resource\_group | Azure/avm-res-resources-resourcegroup/azurerm | 0.5.0 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| owner | Person or team that owns these resources. Used for the owner tag. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Point-to-site VPN users sign in to it with Microsoft Entra ID. | `string` | n/a | yes |
| address\_space | IP range for the hub and all spoke networks in this region. The hub takes the first /22, and the module carves the hub subnets from it. Don't overlap any network you may connect later, such as on-premises or another cloud. | `string` | `"10.0.0.0/16"` | no |
| application\_gateway\_max\_capacity | Most instances that Application Gateway scales out to, from 2 to 125. The minimum is 0, so an idle gateway pays only its fixed price. Used only when enable\_application\_gateway is true. | `number` | `2` | no |
| application\_gateway\_sites | Web apps that Application Gateway publishes on HTTP port 80, keyed by a short site name. For each site: - backend\_fqdn: the app's host name, for example, app-shop-prod-plc-001.azurewebsites.net. The gateway resolves it through the hub's private DNS zones, so it reaches the app's private endpoint, and connects with HTTPS. - host\_names: the public host names this site answers to. Leave it empty for at most one site, which then answers every request that no other site matches. - probe\_path: the path the health probe requests, "/" by default. | ```map(object({ backend_fqdn = string host_names = optional(list(string), []) probe_path = optional(string, "/") }))``` | `{}` | no |
| application\_gateway\_sku | Application Gateway SKU: Standard\_v2 or WAF\_v2. Used only when enable\_application\_gateway is true. WAF\_v2 adds a web application firewall policy in Prevention mode, and costs about 2.5 times as much. Basic isn't offered, because it's still in preview. See the module README. | `string` | `"Standard_v2"` | no |
| bastion\_sku | Azure Bastion SKU: Basic, Standard, or Premium. Used only when enable\_bastion is true. Basic covers portal access for a small team. Changing the SKU later re-creates Bastion, because the hub module replaces it on any SKU change. Poland Central doesn't offer the free Developer SKU. | `string` | `"Basic"` | no |
| enable\_application\_gateway | Create Azure Application Gateway v2 in the hub, with a public IP, to publish the web apps in application\_gateway\_sites to the internet. Adds significant monthly cost. See the module README and docs/adr/0018. | `bool` | `false` | no |
| enable\_bastion | Create Azure Bastion in the hub for secure access to virtual machines. Adds significant monthly cost. See the module README. | `bool` | `false` | no |
| enable\_ddos\_protection | Create an Azure DDoS Network Protection plan and attach it to the hub. Costs about USD 3,000 a month. See the module README. | `bool` | `false` | no |
| enable\_expressroute\_gateway | Create an ExpressRoute gateway in the hub. Adds significant monthly cost, and you need an ExpressRoute circuit to use it. See the module README. | `bool` | `false` | no |
| enable\_firewall | Create Azure Firewall, a firewall policy, and egress rules in the hub, so spokes can reach the internet. Adds significant monthly cost. See the module README. | `bool` | `false` | no |
| enable\_private\_dns\_resolver | Create Azure DNS Private Resolver with an inbound endpoint, so VPN users, offices, and on-premises networks can resolve the private DNS zones. Landing zones use it with spoke\_dns\_mode = resolver. Costs USD 180 a month. See the module README and docs/adr/0009. | `bool` | `false` | no |
| enable\_private\_dns\_zones | Create the Azure Private Link private DNS zones, linked to the hub. Private endpoints in every landing zone register in these zones. On by default, because the Deploy-Private-DNS-Zones policy in 30-governance needs them, and private endpoints don't resolve without them. Costs about USD 19 a month for about 90 zones, plus DNS queries. See the module README. | `bool` | `true` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| enable\_vpn\_gateway | Create a VPN gateway in the hub for site-to-site or point-to-site VPN. Adds significant monthly cost. See the module README. | `bool` | `false` | no |
| enable\_vpn\_point\_to\_site | Let users connect to the hub from their own devices through the VPN gateway, with the Azure VPN Client and Microsoft Entra ID sign-in. Needs enable\_vpn\_gateway. No extra gateway cost beyond small per-connection charges. See the module README and docs/adr/0011. | `bool` | `false` | no |
| environment | Environment component of resource names. | `string` | `"prod"` | no |
| firewall\_sku\_tier | Azure Firewall SKU tier: Basic, Standard, or Premium. Used only when enable\_firewall is true. Basic costs about a third of Standard and handles up to 250 Mbps, which covers a small company. Choose Standard for DNS proxy, FQDNs in network rules, or threat intelligence that blocks traffic. Changing the tier can re-create the firewall and its public IPs, so check the plan. | `string` | `"Basic"` | no |
| instance | Three-digit instance component of resource names. | `string` | `"001"` | no |
| location | Azure region for the hub network, for example, polandcentral. | `string` | `"polandcentral"` | no |
| tags | Extra tags to add to every resource. | `map(string)` | `{}` | no |
| vpn\_client\_address\_pool | IP range that the VPN gateway gives to point-to-site clients. Don't overlap address\_space or the home and office networks your users connect from. Used only when enable\_vpn\_point\_to\_site is true. | `string` | `"172.16.200.0/24"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| application\_gateway\_name | Name of Application Gateway. Null when enable\_application\_gateway is false. |
| application\_gateway\_public\_ip\_address | Public IP address of Application Gateway. Point your domain's DNS A record at it. Null when enable\_application\_gateway is false. |
| dns\_resolver\_inbound\_ip\_addresses | IP addresses of the DNS Private Resolver inbound endpoints. Spokes use them as their DNS servers, and on-premises DNS servers can forward to them. Empty when enable\_private\_dns\_resolver is false. |
| dns\_resource\_group\_name | Name of the resource group that holds the private DNS zones. The Deploy-Private-DNS-Zones policy in the governance layer points at it. |
| firewall\_name | Name of Azure Firewall. Spokes look it up by name to route through it. Null when enable\_firewall is false. |
| firewall\_private\_ip\_address | Private IP address of Azure Firewall, the next hop for spoke route tables. Null when enable\_firewall is false. |
| hub\_virtual\_network\_id | Resource ID of the hub virtual network. Spokes peer with it. |
| hub\_virtual\_network\_name | Name of the hub virtual network. |
| private\_dns\_zone\_resource\_ids | Resource IDs of the Private Link private DNS zones, keyed by the module's zone key. Empty when enable\_private\_dns\_zones is false. |
| resource\_group\_name | Name of the hub resource group. |
| vpn\_client\_address\_pool | IP range of point-to-site VPN clients. Spokes that route through the hub firewall need a route for it. Null when enable\_vpn\_point\_to\_site is false. |
<!-- END_TF_DOCS -->
