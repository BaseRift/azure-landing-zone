# 0009: Spoke name resolution with links first

- **Status:** Accepted; default mode amended by [0023](0023-hub-lookup-and-shared-settings.md)
- **Date:** 2026-11-26

## Context

`20-connectivity` creates the private DNS zones in the hub: 89 `privatelink.*` zones and the VM autoregistration zone `polandcentral.azure.local`. A private DNS zone answers only in the networks linked to it, and peering doesn't change that. So the first spoke, `landing-zones/corp-example`, couldn't resolve any of them. A private endpoint would resolve to its blocked public address, and the spoke's VMs had no DNS names.

CAF's [Private Link and DNS integration at scale](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/private-link-and-dns-integration-at-scale) says: "All Azure virtual networks use the DNS private resolver that's hosted in the hub virtual network."

| | Links from each spoke to each zone | DNS Private Resolver in the hub |
|---|---|---|
| Azure resources in a spoke resolve private endpoints | Yes | Yes, the same result |
| VPN users and office networks resolve private endpoints | No. They can't reach Azure's default DNS. | Yes, through the inbound IP |
| A new spoke | About 90 links, created in a loop | One DNS server setting |
| A new zone, for example, after a library upgrade | One new link in every spoke | Nothing |
| Landing zone deployment needs | Write access to the hub's DNS resource group | Read access to the hub |
| Cost | Free. The retail prices API has no meter for links. | USD 180 a month for one inbound endpoint, plus USD 0.40 per million queries |
| CAF | Deviation | Recommended |

Neither option needs any work for each resource. A link connects a network to a zone, and the `Deploy-Private-DNS-Zones` policy writes each private endpoint's record. A new app service or function app resolves without any change.

## Decision

- **Links by default.** Each landing zone has `spoke_dns_mode`, which defaults to `links`. It lists the zones in the hub's DNS resource group, and links the spoke to each one. The spoke keeps Azure's default DNS.
- **The resolver for hybrid.** Switch to `spoke_dns_mode = "resolver"` with the first VPN gateway, ExpressRoute connection, or need to resolve on-premises names. Turn on `enable_private_dns_resolver` in `20-connectivity` first. The code for both modes is already in place.
- **One VM zone.** In both modes, each spoke links to `polandcentral.azure.local` with autoregistration, through `enable_vm_dns_registration`, so its VMs get DNS names. Only a link with autoregistration registers VMs. A resolver can't.

This deviates from CAF. CAF writes for enterprise scale, with on-premises DNS. A small company with only Azure workloads gets the same resolution for free, and saves USD 2,160 a year. That's this project's opinion, not Microsoft guidance.

## Consequences

- Spokes resolve every hub zone at no cost, and VPN users and offices can't, until the switch.
- Whoever deploys a landing zone needs write access to `rg-hub-dns-prod-plc-001`, for example, the Private DNS Zone Contributor role.
- A plan for a new landing zone shows about 90 link resources in the connectivity subscription.
- When a library upgrade adds a zone to the hub, re-apply every landing zone to link it. The `hub_dns_zone_link_count` output shows how many zones a spoke links to.
- Switching modes removes the links and sets the DNS server, or the reverse. Restart the spoke's VMs afterward, because they keep their DNS settings until a restart.
- A zone allows 1,000 links and 100 autoregistration links, so one regional VM zone serves up to 100 spokes.
