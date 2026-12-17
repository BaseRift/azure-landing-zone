# Roadmap

This page lists what comes next for the BaseRift Landing Zone Accelerator, and what's done. Items are features, in rough order. Each one gets checked off in the release that ships it, and significant design decisions get an [ADR](adr/README.md).

## Next

- [ ] Run the [Azure landing zone assessment](https://learn.microsoft.com/assessments/21765fea-dfe6-4bc4-8bb7-db9df5a6f6c0/) on Microsoft Learn for the deployed platform, and fix each gap or record why the accelerator accepts it for a small business.
- [ ] A template repository that references a release, for deployments that don't need their own copy of the modules ([ADR 0022](adr/0022-instance-repository-that-references-a-release.md)).
- [ ] A role model: Azure roles for Microsoft Entra groups at management group scope, with break-glass accounts and Privileged Identity Management.
- [ ] Alerts: an action group, and service health alerts. See [Known gaps](security-baseline.md#known-gaps).
- [ ] Microsoft Entra ID sign-in and audit logs in the central workspace, behind a flag. It needs Microsoft Entra ID P1 or P2.
- [ ] Budgets for each landing zone, behind a flag.
- [ ] HTTPS on Application Gateway, with a certificate from Key Vault ([ADR 0018](adr/0018-shared-ingress-in-the-hub.md)).
- [ ] A WAF guardrail for the shared gateway. See [Known gaps](security-baseline.md#known-gaps).

## Later

- [ ] A Function App workload with a private endpoint, as the PaaS example for corp landing zones.
- [ ] VM change tracking.
- [ ] A deployment's own ALZ library, so a deployment that references a release can set its own root management group name or hierarchy ([ADR 0019](adr/0019-versioned-modules-and-demo-example.md)).
- [ ] Config-driven vending: many landing zones from one root module, through `modules/subscription-vending`.
- [ ] Multi-region: a second hub in another region, peered to the first, sharing the private DNS zones.
- [ ] An offline test for `modules/governance`, like the other modules have.

## Done

- [x] CI checks: `.github/workflows/ci.yml` runs `terraform fmt -check`, `terraform validate` on every root, TFLint, `terraform test`, Vale, gitleaks, Checkov, and `scripts/check-policy-docs.py` on each pull request, with no Azure sign-in.
- [x] Bootstrap: pipeline identities with their Azure roles, and optional state storage behind `create_state_storage`.
- [x] Deployment workflows: Deploy all, with a plan only mode, and Destroy all, which sign in through OIDC with no secrets, as examples for your own repository ([ADR 0024](adr/0024-manual-deployment-workflows.md), [ADR 0026](adr/0026-destroy-all-workflow.md), [ADR 0027](adr/0027-publish-the-deployment-workflows.md), [ADR 0033](adr/0033-plan-only-mode-in-deploy-all.md)).
- [x] Remote state in Azure Storage for every layer except bootstrap, with one shared `backend.hcl` and a `key` for each layer ([ADR 0024](adr/0024-manual-deployment-workflows.md)).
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
- [x] Documentation site: a public site built from the Markdown docs, with interactive architecture diagrams. It lives in its own repository, and builds from a release of this one ([ADR 0013](adr/0013-documentation-site.md), [ADR 0017](adr/0017-documentation-site-outside-the-landing-zone.md), [ADR 0021](adr/0021-site-in-its-own-repository.md)).
- [x] A BaseRift home page at `/`, with the Landing Zone site under `/landing-zone/` ([ADR 0020](adr/0020-brand-home-and-product-sites.md)).
- [x] A public repository under the MIT License.
- [x] Modules and demo deployment ([ADR 0019](adr/0019-versioned-modules-and-demo-example.md)): every root moved into `examples/demo/`, and each layer became a module in `modules/`, with a changelog, and a guide for clones and instance repositories.
