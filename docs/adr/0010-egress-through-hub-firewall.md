# 0010: Internet egress through Azure Firewall Basic in the hub

- **Status:** Accepted; spoke opt-in amended by [0023](0023-hub-lookup-and-shared-settings.md)
- **Date:** 2026-11-27

## Context

The corp spoke, `landing-zones/corp-example`, had no internet access. Its app subnet turns off default outbound access, and the hub had no firewall. Windows on the example VM couldn't activate or get updates.

`20-connectivity` already had an `enable_firewall` flag, but turning it on wasn't enough. The firewall policy had no rules, so Azure Firewall denied all traffic. The spoke also had no route that sent its traffic to the firewall.

The [hub-spoke reference architecture](https://learn.microsoft.com/azure/architecture/networking/architecture/hub-spoke) says: "The firewall is the primary egress point for traffic from peered spoke virtual networks to the internet."

Poland Central prices from the Azure retail prices API, November 2026:

| Option | Monthly cost | What you get |
|---|---|---|
| Azure Firewall Basic | About USD 288, plus USD 0.065 per GB, plus two public IPs | Central egress, logs, and application rules with FQDNs and FQDN tags. Up to 250 Mbps. No DNS proxy, so no FQDNs in network rules. Threat intelligence only alerts. |
| Azure Firewall Standard | About USD 913, plus USD 0.016 per GB | DNS proxy, FQDNs in network rules, web categories, and threat intelligence that blocks traffic |
| NAT gateway in each spoke | Lower, per spoke | Outbound access, but no central rules or logs |
| Default outbound access | Free | No control or logs. The docs advise an explicit outbound method instead. See [Default outbound access](https://learn.microsoft.com/azure/virtual-network/ip-services/default-outbound-access). |

See [Azure Firewall features by SKU](https://learn.microsoft.com/azure/firewall/features-by-sku).

## Decision

- **Basic by default.** `firewall_sku_tier` defaults to `Basic`. 250 Mbps covers a small company, and Basic costs about a third of Standard. Customers that need DNS proxy or threat intelligence that blocks traffic set `Standard`.
- **Open web rules.** One rule collection group, `rcg-egress`, allows HTTP and HTTPS to any FQDN, and TCP 1688 to the Windows activation servers, from the region's `address_space`. The activation rule uses the IPs that Microsoft publishes, because Basic can't resolve FQDNs in network rules.
- **Each spoke opts in.** A landing zone sets `route_internet_through_hub_firewall = true` to add a route table that sends `0.0.0.0/0` to the firewall. It finds the firewall's IP by name, not through the hub's state.

## Consequences

- The firewall costs about USD 9.50 a day while it runs, whether traffic flows or not. It stays behind `enable_firewall`, which defaults to `false`.
- The firewall logs every flow, but it doesn't filter destinations. A customer that wants an allowlist replaces `*` in `allow-web` with FQDNs or FQDN tags, such as `WindowsUpdate`.
- If Microsoft changes the KMS IPs, Windows activation fails until someone updates `azure_kms_ip_addresses` in `20-connectivity`.
- Moving to Standard later can re-create the firewall, its policy, and its public IPs, because Standard doesn't need the management IP. Check the plan before you apply, and warn partners that allowlist the firewall's public IP.
- Spoke route tables turn off BGP route propagation, so a future VPN or ExpressRoute gateway sends on-premises traffic through the firewall too.
- A landing zone plan with the route turned on fails until the firewall exists, which keeps the deployment order clear.
