# Roadmap

This page lists what comes next and what's done. Each item gets checked off when its change merges. Significant design decisions get an [ADR](adr/README.md).

## Next

- [ ] Deploy the platform: `10-management`, `20-connectivity`, then `30-governance`, and run remediation.
- [ ] Run the [Azure landing zone assessment](https://learn.microsoft.com/assessments/21765fea-dfe6-4bc4-8bb7-db9df5a6f6c0/) on Microsoft Learn for the deployed platform. Add an item here for each gap it finds, or record why the accelerator accepts the gap for a small business.
- [ ] An instance repository that references a release ([ADR 0022](adr/0022-instance-repository-that-references-a-release.md)): create the repository with roots like `examples/demo/`, pin every module `source` and the library `custom_url` to the latest tag, and mark it as a GitHub template repository. Then add a step to [Release a new version](use-baserift.md#release-a-new-version) that bumps its refs and plans each layer. Choose the repository's name first, and decide whether it deploys to its own tenant or takes turns with the demo.
- [ ] Migrate state: turn on `create_state_storage`, add a git-ignored `backend.hcl` that every layer shares, and migrate each layer's state. Each layer sets only its own key in `providers.tf`, for example, `backend "azurerm" { key = "10-management.tfstate" }`. `examples/demo/bootstrap/` keeps local state.
- [ ] Role model: assign Azure roles to Microsoft Entra groups at management group scope, not to individual users. For example, platform owners on `alz-platform`, network operators on `alz-connectivity`, and readers on `alz`. Decide whether Terraform creates the groups or only references them, and cover break-glass accounts and Privileged Identity Management. Record the design in an ADR.
- [ ] Alerts: an action group in `10-management`, and add back `Deploy-SvcHealth-BuiltIn` for service health alerts. Decide who gets the alerts. See [Known gaps](security-baseline.md#known-gaps).
- [ ] Export Microsoft Entra ID sign-in and audit logs to the central workspace, behind a flag. It needs Microsoft Entra ID P1 or P2, so check the tenant's license first.
- [ ] Budgets for each landing zone: turn on the `budget_enabled` feature of `avm-ptn-alz-sub-vending` in `modules/subscription-vending`, behind an `enable_budget` flag that defaults to `false`, with an amount and alert recipients as inputs. Check the cost of budgets and their alerts before you add them.
- [ ] HTTPS on Application Gateway: a certificate for your domain in Key Vault, a user-assigned managed identity with **Key Vault Secrets User**, a secret ID without a version, so renewals apply on their own, an HTTPS listener with the domain in `host_names`, and a redirect from HTTP. Choose the certificate source first, and check the price of Key Vault and the certificate. See [ADR 0018](adr/0018-shared-ingress-in-the-hub.md).
- [ ] Decide on a WAF guardrail for the shared gateway. ALZ assigns `Audit-AppGW-WAF` at landing zone scope, where it can't see the gateway in the hub. See [Known gaps](security-baseline.md#known-gaps).

## Later

- [ ] A Function App workload in its own `examples/demo/workloads/` folder, with a private endpoint, as the PaaS example for corp landing zones. It's also a private back end to publish through Application Gateway. Check the plan's price first. `Deploy-Diag-FunctionApp` in `30-governance` already covers its logs.

- [ ] VM change tracking: `Deploy-VM-ChangeTrack` and `Deploy-VMSS-ChangeTrack`, with their own data collection rule in `10-management`. Check the ingestion cost first.
- [ ] GitHub Actions pipeline: plan on each pull request, apply with approval, and sign in with OIDC through the `bootstrap` identities. For customers on Azure DevOps, add federated credentials for a service connection, and test how a job reads a referenced BaseRift release with Git ([ADR 0019](adr/0019-versioned-modules-and-demo-example.md)). Write `examples/demo/shared.tfvars` and each layer's `terraform.tfvars` from one GitHub environment variable for each file, and pass the shared file to each layer with `Get-VarFileArgument` from `scripts/Layers.psm1` ([ADR 0023](adr/0023-hub-lookup-and-shared-settings.md)). The apply identity gets Owner at the tenant root group, and the `plan` identity gets Reader. Record the role model in an ADR. The repository is public, so required reviewers on the `prod` environment are available. Do the state migration first.
- [ ] Dependabot version updates for GitHub Actions and Terraform, monthly, with AVM bumps and provider bumps in separate groups, and a 7-day `cooldown`. CI already validates each pull request. First, add the Windows, Linux, and macOS hashes to each root's lock file with `terraform providers lock`. Then check the first pull requests: the docs don't say whether `directories` accepts globs, which names group patterns match, or which platform hashes Dependabot writes to `.terraform.lock.hcl`. Today, Dependabot alerts are on, and security updates are off.
- [ ] A deployment's own ALZ library: a root loads a copy of the architecture file last, with `library_overwrite_enabled = true`, so a deployment that references a release can set its own root management group display name or hierarchy. Spike it first. Until then, a customer's clone edits one line in `modules/governance/lib` ([ADR 0019](adr/0019-versioned-modules-and-demo-example.md)).
- [ ] Config-driven vending: many landing zones from one root module, through `modules/subscription-vending`.
- [ ] Multi-region: a second hub in another region, peered to the first, sharing the private DNS zones. The hub module already supports several hubs through `hub_virtual_networks`, but `20-connectivity` creates one `primary` hub today. Decide the address plan and region codes per region, and record the design in an ADR.
- [ ] An offline test for `modules/governance`, with mocked `alz` and `azapi` providers, like the other modules have.
- [ ] Pin the provider versions that `modules/bootstrap` tests with to azurerm 4.x, the version the demo root deploys. Today the tests resolve azurerm 5.
- [ ] ADR 0015 cleanups: build the Application Gateway subnet ID in `modules/connectivity` with an `azapi` provider function, and move the inline names, such as `rcg-egress`, `tfstate`, and the `diag-` and `github-` names, into `locals`.
- [ ] Make the variable descriptions in the demo landing zone and workload roots follow the platform roots: a short description that points to the module's README.

## Done

- [x] CI checks: `.github/workflows/ci.yml` runs `terraform fmt -check`, `terraform validate` on every root, TFLint, `terraform test`, Vale, and `scripts/check-policy-docs.py` on each pull request, with no Azure sign-in. `scripts/ship.ps1` waits for it before it merges.
- [x] Bootstrap: pipeline identities, and optional state storage behind `create_state_storage`.
- [x] `10-management`: the Log Analytics workspace, and the data collection rule and identity for VM monitoring.
- [x] `20-connectivity`: the hub virtual network, private DNS zones, and an optional firewall. Diagnostic settings come from policy ([ADR 0007](adr/0007-diagnostics-through-policy.md)).
- [x] `30-governance`: the management group hierarchy and ALZ policies through `avm-ptn-alz`, with a custom `lib/`. `Deploy-Private-DNS-Zones` points at the hub's zones ([ADR 0003](adr/0003-trimmed-alz-library.md)).
- [x] Internet egress through Azure Firewall Basic in the hub, as an opt-in for each spoke ([ADR 0010](adr/0010-egress-through-hub-firewall.md)).
- [x] Landing zones follow the hub's features through `modules/hub-lookup`, and every layer reads the tenant and subscription IDs from `examples/demo/shared.tfvars` ([ADR 0023](adr/0023-hub-lookup-and-shared-settings.md)).
- [x] Point-to-site VPN with Microsoft Entra ID sign-in, behind its own flag ([ADR 0011](adr/0011-point-to-site-vpn-with-entra-id.md)).
- [x] First example landing zone (corp) on `avm-ptn-alz-sub-vending`, with an example Windows VM workload. `30-governance` places landing zone subscriptions ([ADR 0008](adr/0008-landing-zones-before-vending.md)).
- [x] `modules/subscription-vending`: one wrapper over `avm-ptn-alz-sub-vending` with the hub integration (peering, DNS, egress routes), so each landing zone is one module call ([ADR 0012](adr/0012-spoke-module.md)).
- [x] VM monitoring: the Azure Monitor Agent through `Deploy-VM-Monitoring`, with one data collection rule and identity in `10-management`, so VM guest logs reach the central workspace ([ADR 0014](adr/0014-vm-monitoring-through-policy.md)).
- [x] Application Gateway in the hub, behind `enable_application_gateway`: Standard_v2 by default, WAF_v2 one variable away, and an HTTP listener that publishes private web apps through their private endpoints ([ADR 0018](adr/0018-shared-ingress-in-the-hub.md)).
- [x] Documentation site: a public site built from the Markdown docs, with interactive architecture diagrams, built by `scripts/build-site.ps1`, which has since moved to the site's repository ([ADR 0013](adr/0013-documentation-site.md), [ADR 0017](adr/0017-documentation-site-outside-the-landing-zone.md)).
- [x] A BaseRift home page at `/`, with the Landing Zone site under `/landing-zone/` ([ADR 0020](adr/0020-brand-home-and-product-sites.md)).
- [x] The documentation site moves to its own repository, and builds from a clone of this one ([ADR 0021](adr/0021-site-in-its-own-repository.md)). Site work now lives on that repository's roadmap.
- [x] A public repository: the MIT License, contribution guidelines, a security policy, and issue and pull request templates.
- [x] Modules and demo deployment ([ADR 0019](adr/0019-versioned-modules-and-demo-example.md)), in stages:
  - [x] Stage 1: move every root into `examples/demo/`, with no other change.
  - [x] Stage 2: extract `modules/management`.
  - [x] Stage 3: extract `modules/connectivity`.
  - [x] Stage 4: extract `modules/governance`, with `lib/` inside the module.
  - [x] Stage 5: extract `modules/bootstrap`.
  - [x] Stage 6: changelog, a guide for clones and instance repositories, and the `v0.1.0` tag.
