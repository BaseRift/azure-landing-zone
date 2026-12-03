# 0018: Shared ingress through Application Gateway in the hub

- **Status:** Accepted
- **Date:** 2026-12-03

## Context

The test web app in `workloads/corp-example-vm` must be reachable from the internet. It sits in a corp landing zone, with public network access off, behind a private endpoint. `Deny-Public-Endpoints` on `alz-corp` blocks a public app, and `Deny-Public-IP-On-NIC` blocks public IPs on network interfaces.

CAF puts ingress in the workload's landing zone: "Use WAF within a landing-zone virtual network for protecting inbound HTTP/S traffic from the internet." See [Plan for inbound and outbound internet connectivity](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/plan-for-inbound-and-outbound-internet-connectivity).

Each gateway has a fixed price, whether traffic flows or not. Poland Central prices from the Azure retail prices API, December 2026, for 730 hours:

| SKU | Fixed price a month | Each capacity unit, all month | Notes |
|---|---|---|---|
| Basic | USD 19.71 | USD 5.84 | Preview, behind a feature flag. 99.9% SLA, 200 connections a second, 5 listeners, and no WAF. |
| Standard_v2 | USD 146.00 | USD 5.84 | Autoscale, zones, and a 99.95% SLA. |
| WAF_v2 | USD 375.80 | USD 10.51 | Standard_v2 plus the Microsoft default rule set and bot protection. |

A Standard public IP adds USD 3.65 a month. See [Application Gateway v2](https://learn.microsoft.com/azure/application-gateway/overview-v2) for the SKU limits.

## Decision

- **One shared gateway in the hub.** `20-connectivity` creates Application Gateway v2 behind `enable_application_gateway`, which defaults to `false`. Each published app is one entry in `application_gateway_sites`. The gateway reaches each app's private endpoint over the hub-spoke peering, and resolves its name through the hub's private DNS zones.
- **Standard_v2 by default, WAF_v2 one variable away.** `application_gateway_sku = "WAF_v2"` adds a WAF policy in Prevention mode, with the Microsoft default rule set 2.1. Basic is left out while it's in preview.
- **HTTP on the front end for now, HTTPS to the back end.** The listener uses HTTP until a domain and a certificate in Key Vault exist. The gateway always connects to App Service with HTTPS, because apps with `https_only` redirect HTTP to their own host name.
- **Its own /24 with no route table.** The gateway gets the second /24 of the hub's /22. The hub module's route table sends `0.0.0.0/0` to the firewall, and v2 doesn't support that. See [Application Gateway infrastructure configuration](https://learn.microsoft.com/azure/application-gateway/configuration-infrastructure).

## Consequences

- A small company pays one fixed price for every app it publishes, instead of one for each landing zone. This is the trade-off against CAF's guidance, and it's this project's own judgment. When a workload team needs its own rules, release cadence, or WAF tuning, give it a gateway in its own landing zone, as CAF recommends.
- The platform team owns every app's route. Publishing a new app is a change to `20-connectivity`, and an apply of the hub layer.
- Apps stay private in their corp landing zones, and the corp guardrails stay intact. Only the gateway has a public IP. This bends the CAF split between corp and online landing zones: an app can be internet-facing without moving to `alz-online`.
- Azure Firewall doesn't inspect inbound traffic. Inbound requests go from the gateway to the back end over the peering, and replies take the same path back, because spokes send only `0.0.0.0/0` to the firewall.
- With Standard_v2, nothing filters attacks at the edge. Switching to WAF_v2 is one variable. Read the plan before you apply it on a deployed gateway.
- App Service sees the app's own host name, not the visitor's, because the gateway overrides the host header. A custom domain on the app fixes that later.
- `20-connectivity` needs Terraform 1.11 or later, for `avm-res-network-networksecuritygroup`.
