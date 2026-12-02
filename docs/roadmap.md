# Roadmap

This page lists what comes next and what's done. Each item gets checked off when its change merges. Significant design decisions get an [ADR](adr/README.md).

## Next

- [ ] Deploy the platform: `10-management`, `20-connectivity`, then `30-governance`, and run remediation.
- [ ] Migrate state: turn on `create_state_storage`, add `backend.hcl`, and migrate each layer's state.
- [ ] Role model: assign Azure roles to Microsoft Entra groups at management group scope, not to individual users. For example, platform owners on `alz-platform`, network operators on `alz-connectivity`, and readers on `alz`. Decide whether Terraform creates the groups or only references them, and cover break-glass accounts and Privileged Identity Management. Record the design in an ADR.
- [ ] Budgets for each landing zone: turn on the `budget_enabled` feature of `avm-ptn-alz-sub-vending` in `modules/subscription-vending`, behind an `enable_budget` flag that defaults to `false`, with an amount and alert recipients as inputs. Check the cost of budgets and their alerts before you add them.

- [ ] Application Gateway in front of the test web app in `workloads/corp-example-vm` (`enable_web_app`). Decide whether ingress is shared in the hub or deployed in each landing zone, check the price of Standard_v2 and WAF_v2 first, and put the gateway behind a flag. Record the design in an ADR. Then remove the test web app, or replace it with a real back end.

## Later

- [ ] A Function App workload in its own `workloads/` folder, with a private endpoint, as the PaaS example for corp landing zones. It replaces the test web app in `workloads/corp-example-vm`. Check the plan's price first. `Deploy-Diag-FunctionApp` in `30-governance` already covers its logs.

- [ ] VM change tracking: `Deploy-VM-ChangeTrack` and `Deploy-VMSS-ChangeTrack`, with their own data collection rule in `10-management`. Check the ingestion cost first.
- [ ] GitHub Actions pipeline: plan on each pull request, apply with approval, and sign in with OIDC through the `bootstrap` identities. First, check that the repository's GitHub plan supports required reviewers on the `prod` environment. If it doesn't, limit `prod` to the `main` branch, or start apply jobs only by hand.
- [ ] Deploy the documentation site from GitHub Actions instead of the Terraform provisioner, together with the pipeline work.
- [ ] Move the documentation site to an online landing zone. It's public, so it belongs in `alz-online`, not `alz-corp`. Needs a first online landing zone.
- [ ] Config-driven vending: many landing zones from one root module, through `modules/subscription-vending`.
- [ ] Generate the site's spoke diagram from the landing zone map, once config-driven vending exists, so it can't drift. Until then, the site build fails when a landing zone has no shape.
- [ ] Multi-region: a second hub in another region, peered to the first, sharing the private DNS zones. The hub module already supports several hubs through `hub_virtual_networks`, but `20-connectivity` creates one `primary` hub today. Decide the address plan and region codes per region, and record the design in an ADR.

## Done

- [x] Bootstrap: pipeline identities, and optional state storage behind `create_state_storage`.
- [x] `10-management`: the Log Analytics workspace.
- [x] `20-connectivity`: the hub virtual network, private DNS zones, and an optional firewall. Diagnostic settings come from policy ([ADR 0007](adr/0007-diagnostics-through-policy.md)).
- [x] `30-governance`: the management group hierarchy and ALZ policies through `avm-ptn-alz`, with a custom `lib/`. `Deploy-Private-DNS-Zones` points at the hub's zones ([ADR 0003](adr/0003-trimmed-alz-library.md)).
- [x] Internet egress through Azure Firewall Basic in the hub, as an opt-in for each spoke ([ADR 0010](adr/0010-egress-through-hub-firewall.md)).
- [x] Point-to-site VPN with Microsoft Entra ID sign-in, behind its own flag ([ADR 0011](adr/0011-point-to-site-vpn-with-entra-id.md)).
- [x] First example landing zone (corp) on `avm-ptn-alz-sub-vending`, with an example Windows VM workload. `30-governance` places landing zone subscriptions ([ADR 0008](adr/0008-landing-zones-before-vending.md)).
- [x] `modules/subscription-vending`: one wrapper over `avm-ptn-alz-sub-vending` with the hub integration (peering, DNS, egress routes), so each landing zone is one module call ([ADR 0012](adr/0012-spoke-module.md)).
- [x] VM monitoring: the Azure Monitor Agent through `Deploy-VM-Monitoring`, with one data collection rule and identity in `10-management`, so VM guest logs reach the central workspace ([ADR 0014](adr/0014-vm-monitoring-through-policy.md)).
- [x] Documentation site: a public site built from the Markdown docs, with interactive architecture diagrams, on Azure Static Web Apps Free in `workloads/corp-example-vm`, behind `enable_static_web_app` ([ADR 0013](adr/0013-documentation-site.md)).
