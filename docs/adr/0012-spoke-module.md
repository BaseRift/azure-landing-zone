# 0012: One module for every spoke's hub integration

- **Status:** Proposed
- **Date:** 2026-11-30

## Context

[ADR 0008](0008-landing-zones-before-vending.md) had each landing zone call `avm-ptn-alz-sub-vending` directly, with no wrapper, because a `modules/spoke-network` wrapper "would mostly repeat this module."

Since then, ADRs 0009, 0010, and 0011 added the code that attaches a spoke to *this* hub: lookups of the hub network, the firewall, the resolver, and the DNS zones; about 90 DNS zone links or the resolver IP; the route to the firewall and the VPN return route; and the peering's gateway settings. In `landing-zones/corp-example`, that was about 200 of its 230 lines, and none of it was specific to the corp example. A second spoke would copy all of it, and a fix, such as the VPN return route in ADR 0011, would have to land in every copy.

This project's rule allows a wrapper "only when it adds opinions: naming, tags, diagnostics, fixed subnet layouts, or secure defaults." This code is exactly that kind of opinion. CAF also expects the platform team to deliver networking the same way every time. See [Subscription vending](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-area/subscription-vending).

## Decision

- **One wrapper.** `modules/subscription-vending` wraps `avm-ptn-alz-sub-vending` and owns names, tags, the hub lookups, both DNS modes, the egress routes, and every cost flag. A landing zone is one module call, plus its own variables and outputs.
- **Not several small modules.** The route table and the DNS servers are *inputs* to the AVM module. Separate DNS and routing modules would return values that each landing zone wires back in, which is the repetition this ADR removes.
- **Subnets as a map.** Each subnet key gets its own network security group and, with egress on, its own route table. The default is one `app` /26, as before.
- **Hub names from `modules/naming`.** The module builds the hub's names with the hub's own environment and instance, `prod` and `001` by default, so a `dev` spoke still finds the prod hub. A `hub` object overrides any name.
- **Firewall rules stay in the hub.** `20-connectivity` owns the firewall policy. A spoke only opts in to the route. Rule collection groups for each spoke are possible later, but they'd need priority coordination and write access to the hub.
- **Offline tests.** `tests/unit.tftest.hcl` plans the module with mocked providers and checks names, routes, and both DNS modes, with no Azure sign-in.

This ADR keeps ADR 0008's one root module and one state for each landing zone. It replaces only the "no wrapper" part.

## Consequences

- A new spoke is a new folder with one module call. A fix to the hub integration lands in every spoke on its next apply.
- The landing zone's own variables lose their validations, because the module checks the same values. Only `tenant_id`, which the provider uses, keeps one.
- Moving a deployed spoke into the module changes its resource addresses. Add `moved` blocks, or Terraform destroys and re-creates the network. `corp-example` had no deployed resources at the time of this change, so it needed none.
- Changing a subnet key, its `netnum`, or its `prefix_length` re-creates the subnet.
- The module is a step toward config-driven vending: one root module could later call it with `for_each` over a map of landing zones.
