# Roadmap

This page lists what's done and what comes next. Each item gets checked off when its change merges. Significant design decisions get an [ADR](adr/README.md).

- [x] Bootstrap: CI/CD identities, and state storage behind `create_state_storage`. The `local_operator_object_ids` variable gives local operators `Storage Blob Data Contributor` on the state account.
- [ ] Migrate state: Turn on `create_state_storage`, add `backend.hcl`, and migrate each layer's state.
- [x] 10-management: Log Analytics workspace. Data collection rules come later, with VM monitoring.
- [x] 20-connectivity: Hub virtual network, private DNS zones, and an optional firewall. Diagnostic settings come from policy (ADR 0007).
- [x] 30-governance: Management group hierarchy and ALZ policies through `avm-ptn-alz`, with a custom `lib/`. `Deploy-Private-DNS-Zones` points at the hub's zones.
- [ ] Deploy the platform: `10-management`, `20-connectivity`, then `30-governance`, and run remediation.
- [ ] Role model: assign Azure roles to Microsoft Entra groups at management group scope, not to individual users. For example, platform owners on `alz-platform`, network operators on `alz-connectivity`, and readers on `alz`. Decide whether Terraform creates the groups or only references them, and cover break-glass accounts and Privileged Identity Management. Record the design in an ADR.
- [x] First example landing zone (corp) on `avm-ptn-alz-sub-vending`, with an example Windows VM workload. `30-governance` places landing zone subscriptions (ADR 0008).
- [x] `modules/subscription-vending`: one wrapper over `avm-ptn-alz-sub-vending` with the hub integration (peering, DNS, egress routes), so each landing zone is one module call (ADR 0012). Config-driven vending of many landing zones from one root comes later.
- [x] Documentation site: a public site built from the Markdown docs, with interactive architecture diagrams, on Azure Static Web Apps Free in `workloads/corp-example-vm`, behind `enable_static_web_app` (ADR 0013).
- [ ] Move the documentation site to an online landing zone. It's public, so it belongs in `alz-online`, not `alz-corp`. Needs a first online landing zone.
- [ ] Generate the site's spoke diagram from the landing zone map, once config-driven vending exists, so it can't drift. Until then, the site build fails when a landing zone has no shape.
- [ ] Deploy the documentation site from GitHub Actions instead of the Terraform provisioner, together with the pipeline work.
- [ ] Budgets for each landing zone: turn on the `budget_enabled` feature of `avm-ptn-alz-sub-vending` in `modules/subscription-vending`, behind an `enable_budget` flag that defaults to `false`, with an amount and alert recipients as inputs. Check the cost of budgets and their alerts before you add them.
- [ ] Multi-region: a second hub in another region, peered to the first, sharing the private DNS zones. The hub module already supports several hubs through `hub_virtual_networks`, but `20-connectivity` creates one `primary` hub today. Decide the address plan and region codes per region, and record the design in an ADR.
- [ ] Later: GitHub Actions pipeline (plan on PR, apply with approval, OIDC).
  - Open question: the repository is private on GitHub Pro. Pro supports environments in private repositories, but GitHub's docs don't confirm required reviewers there. Create the `prod` environment and check for the **Required reviewers** option. If it's missing, limit `prod` to the `main` branch, or start apply jobs only with `workflow_dispatch`.
