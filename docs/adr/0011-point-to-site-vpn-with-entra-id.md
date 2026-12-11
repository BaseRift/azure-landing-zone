# 0011: Point-to-site access with Microsoft Entra ID sign-in

- **Status:** Accepted; spoke settings amended by [0023](0023-hub-lookup-and-shared-settings.md)
- **Date:** 2026-11-28

## Context

Administrators need to reach private resources, such as the corp example VM, from their own devices. Today the only way in is Azure Bastion, which gives RDP and SSH through the portal, but no network access to private IPs or private endpoints.

`20-connectivity` already had an `enable_vpn_gateway` flag, but the gateway had no point-to-site (P2S) configuration. The hub module, `avm-ptn-alz-connectivity-hub-and-spoke-vnet` 0.18.4, accepts one through `vpn_point_to_site`.

Poland Central prices from the Azure retail prices API, November 2026:

| Option | Monthly cost | What you get |
|---|---|---|
| P2S on `VpnGw1AZ`, active-standby, Microsoft Entra ID | About USD 157 with one public IP, plus USD 0.01 an hour for each connection beyond those the SKU includes | Network access to the hub and spokes. Entra ID sign-in, so multifactor authentication and Conditional Access apply. No certificates. |
| P2S on `VpnGw1AZ`, active-active | About USD 164 with three public IPs | The same, with two gateway instances that both run. An active-active gateway with P2S needs a third public IP. The docs say: "a third Public IP is required to support the P2S endpoint alongside the two IPs used for Active-Active instances." See [Basic public IP migration](https://learn.microsoft.com/azure/vpn-gateway/basic-public-ip-migrate-about). |
| P2S on `VpnGw1AZ`, certificates | The same as active-standby | Works with the VPN clients built into Windows, macOS, and iOS, but you issue, rotate, and revoke a certificate for each user |
| Azure Bastion Basic | About USD 142 | RDP and SSH in the portal only. No access to private endpoints. |
| VPN gateway Basic SKU | About USD 26 | Not an option. The docs say: "The VPN gateway can't use the Basic SKU or a policy-based VPN type." |

See [Configure P2S VPN Gateway for Microsoft Entra ID authentication](https://learn.microsoft.com/azure/vpn-gateway/point-to-site-entra-gateway).

## Decision

- **Entra ID sign-in, OpenVPN only.** The gateway sets `vpn_auth_types = ["AAD"]` and `vpn_client_protocols = ["OpenVPN"]`. It matches the Entra ID sign-in on the corp example VM, and it leaves no certificates to manage.
- **The Microsoft-registered Azure VPN Client.** The audience is `c632b3df-fb67-4d84-bdcf-b95ad541b5c8`. It needs no app registration or admin consent. Manually registered clients retire on March 31, 2028.
- **Behind its own flag.** `enable_vpn_point_to_site` defaults to `false` and needs `enable_vpn_gateway`.
- **Active-standby, with one public IP.** The hub module defaults to active-active, so the layer sets `vpn_active_active_enabled = false` and one IP configuration. Active-active needs two more public IPs with P2S, and the docs describe no benefit for P2S users: after a failover, they reconnect in both modes. The `VpnGw1AZ` SKU still spreads the two instances across availability zones. See [About active-active VPN gateways](https://learn.microsoft.com/azure/vpn-gateway/about-active-active-gateways).
- **A fixed client range.** `vpn_client_address_pool` defaults to `172.16.200.0/24`, outside the default `10.0.0.0/16` address space and outside the `192.168.0.0/16` that most home routers use.
- **DNS by IP for now.** VPN clients can't resolve the private DNS zones until `enable_private_dns_resolver` is on, which costs USD 180 a month. See [ADR 0009](0009-spoke-dns-links-first.md).
- **Replies to VPN clients skip the firewall.** Spokes that route `0.0.0.0/0` to the firewall turn off gateway route propagation (see [ADR 0010](0010-egress-through-hub-firewall.md)). Their replies to VPN clients would go to the firewall, which drops them because it never saw the request. A landing zone that sets `vpn_client_address_pool` gets a route for that range with the next hop `VirtualNetworkGateway`.

## Consequences

- The gateway and its public IP cost about USD 5.20 a day while they run, whether anyone connects.
- During a failover or maintenance, VPN users disconnect and the Azure VPN Client reconnects them. To switch to active-active later, add two IP configurations and set `vpn_active_active_enabled = true`. The docs say a mode change "can take approximately 45 minutes." See [Change active-active mode](https://learn.microsoft.com/azure/vpn-gateway/gateway-change-active-active). It takes 30 to 45 minutes to create, and about as long to delete.
- Any user in the tenant can sign in to the VPN. Conditional Access is the place to limit it, and the role model on the roadmap should cover it.
- Network security groups in the spokes allow VPN traffic through the default `AllowVnetInBound` rule, because the `VirtualNetwork` service tag includes the client range. Tighten it with a rule for `vpn_client_address_pool` when a customer needs to.
- VPN traffic to spokes isn't inspected or logged by the firewall. To inspect it, route the client range through the firewall from both the spokes and `GatewaySubnet`. That's a later change.
- The Azure VPN Client runs on Windows 11 and macOS. The Linux client retired in August 2026, so Linux users need a certificate-based profile.
