# Architecture decision records

An architecture decision record (ADR) captures one significant design decision: the context, the decision, and its consequences. ADRs explain *why* the code looks the way it does, which the code itself can't tell you.

## Decisions

| ADR | Decision | Status |
|---|---|---|
| 0001 | [Naming convention](0001-naming-convention.md): the CAF pattern `<type>-<workload>-<env>-<region>-<instance>`, with no organization prefix. | Accepted |
| 0002 | [Local Terraform state first](0002-local-state-first.md): every layer keeps local state until the migration, and `examples/demo/bootstrap/` keeps it for good. | Accepted; remote state from 0024 |
| 0003 | [Trimmed ALZ library on avm-ptn-alz](0003-trimmed-alz-library.md): the official ALZ library, trimmed to 28 policy assignments at the time (34 today), with exact version pins. | Accepted |
| 0004 | [Deploy governance last](0004-governance-last.md): management, then connectivity, then governance, because the policies need the workspace and the DNS zones. | Accepted |
| 0005 | [Full CAF platform hierarchy with separate platform subscriptions](0005-separate-platform-subscriptions.md): all four platform groups, with subscriptions only where something is deployed. | Accepted |
| 0006 | [One Terraform state per platform layer](0006-one-state-per-layer.md): each platform area is its own root module, and layers find each other by name. | Accepted |
| 0007 | [Diagnostic settings through policy](0007-diagnostics-through-policy.md): Azure Policy sends resource logs to the central workspace, so layers don't create their own settings. | Accepted |
| 0008 | [Landing zones before subscription vending](0008-landing-zones-before-vending.md): one root module and one state for each landing zone, and `30-governance` places every subscription. | Accepted |
| 0009 | [Spoke name resolution with links first](0009-spoke-dns-links-first.md): spokes link to the private DNS zones, and the paid DNS resolver waits for hybrid connectivity. | Accepted; default mode amended by 0023 |
| 0010 | [Internet egress through Azure Firewall Basic in the hub](0010-egress-through-hub-firewall.md): Basic by default, and each spoke opts in to route its internet traffic through it. | Accepted; spoke opt-in amended by 0023 |
| 0011 | [Point-to-site access with Microsoft Entra ID sign-in](0011-point-to-site-vpn-with-entra-id.md): OpenVPN with Entra ID sign-in, behind its own flag, with no certificates to manage. | Accepted; spoke settings amended by 0023 |
| 0012 | [One module for every spoke's hub integration](0012-spoke-module.md): `modules/subscription-vending` owns peering, DNS, egress routes, and cost flags, so a landing zone is one module call. | Accepted |
| 0013 | [A static documentation site, built from the repository's Markdown](0013-documentation-site.md): plain HTML, CSS, and SVG, rendered by Pandoc and hosted on Azure Static Web Apps Free. | Superseded by 0017 |
| 0014 | [Virtual machine monitoring through policy](0014-vm-monitoring-through-policy.md): `Deploy-VM-Monitoring` installs the Azure Monitor Agent and links one data collection rule from `10-management` to every VM. | Accepted |
| 0015 | [Use azapi for hand-written code](0015-azapi-primary-provider.md): one `azapi` provider reaches every subscription, so layers and modules need no aliased providers. `azurerm` appears only where an AVM module needs it, and in `bootstrap`. | Accepted |
| 0016 | [Diagnostics for App Service through two built-in policies](0016-app-service-diagnostics-through-policy.md): `Deploy-Diag-AppService` and `Deploy-Diag-FunctionApp` at `alz` cover `microsoft.web/sites`, which `Deploy-Diag-LogsCat` misses. | Accepted |
| 0017 | [Build the documentation site here, and host it outside the landing zone](0017-documentation-site-outside-the-landing-zone.md): the build from ADR 0013 stays, and no layer deploys the site. | Superseded by 0021 |
| 0018 | [Shared ingress through Application Gateway in the hub](0018-shared-ingress-in-the-hub.md): one Standard_v2 gateway in `20-connectivity` publishes private apps from the spokes, with WAF_v2 one variable away. | Accepted |
| 0019 | [Ship BaseRift as modules, with a demo deployment in examples](0019-versioned-modules-and-demo-example.md): platform layers become modules in `modules/`, `examples/demo/` deploys them, and customers tailor roots and config, not modules. | Accepted |
| 0020 | [A BaseRift home page, with each accelerator's site under its own path](0020-brand-home-and-product-sites.md): the brand home page is `/`, the Landing Zone site moves to `/landing-zone/`, and one build and design serve both. | Accepted; build location superseded by 0021 |
| 0021 | [Move the documentation site to its own repository](0021-site-in-its-own-repository.md): the site builds from a clone of this repository in a sibling folder, and this repository doesn't depend on it. | Accepted |
| 0022 | [Keep an instance repository that references a release](0022-instance-repository-that-references-a-release.md): a separate repository calls `modules/` by git source pinned to the latest tag, and each release updates it and plans it. | Accepted |
| 0023 | [Landing zones follow the hub, and layers share one settings file](0023-hub-lookup-and-shared-settings.md): `modules/hub-lookup` finds the hub's firewall, gateway, and resolver, so hub features are switched only in `20-connectivity`, and `shared.tfvars` holds the tenant and subscription IDs. | Accepted |
| 0024 | [Three manual deployment workflows](0024-manual-deployment-workflows.md): deploy all plans and applies each layer in turn, and for everyday changes, an apply run applies only the plans you reviewed, because GitHub Team has no approval pause in private repositories. | Accepted; settings source amended by 0025, deploy all by 0031, and plan and apply removed by 0033 |
| 0025 | [Commit the demo's settings in the private repository](0025-commit-the-demo-settings.md): `backend.hcl` and the `.tfvars` files are committed here and excluded from the public sync, because they hold no secrets, and gitleaks guards against new ones. | Accepted |
| 0026 | [A destroy all workflow](0026-destroy-all-workflow.md): a fourth manual workflow destroys the layers you tick, in reverse order, after you type `destroy`, because GitHub Team has no approval pause. | Accepted; amended by 0032 |
| 0027 | [Publish the deployment workflows as examples](0027-publish-the-deployment-workflows.md): the four deployment workflows go public, and can't reach Azure from a fork or the public repository, because they run only by hand and the sign-in trusts one repository's IDs. | Accepted; amended by 0031, 0032, and 0033 |
| 0028 | [Publish the coding assistant's rules, and disclose its use](0028-publish-the-ai-instructions.md): `CLAUDE.md` goes public with the rules that apply to any clone, the private workflow moves to a private rules file, and the README says how AI assists. | Accepted |
| 0029 | [Publish the community health files](0029-publish-the-community-health-files.md): the contributing guide, security policy, issue forms, and pull request template go public, and the maintainers' runbook moves to a private page. | Accepted |
| 0030 | [Scan the Terraform code with Checkov](0030-checkov-for-iac-scanning.md): CI scans the modules, the AVM modules they call, and the workflows for insecure settings, offline, and leaves secrets to gitleaks. | Accepted |
| 0031 | [A plan job and an apply job for each layer in deploy all](0031-deploy-all-jobs-per-layer.md): deploy all chains the layers with `needs`, and each one calls a reusable workflow that plans as Reader and applies as Owner. | Accepted; amended by 0033 |
| 0032 | [Destroy all runs every layer, with two jobs for each](0032-destroy-all-jobs-per-layer.md): destroy all has no checkboxes, and plans and destroys one layer at a time in reverse order, after you type `destroy`. | Accepted |
| 0033 | [A plan only mode in deploy all replaces the plan and apply workflows](0033-plan-only-mode-in-deploy-all.md): tick `plan_only` to read every plan and apply nothing, with the trade-off that the next run makes new plans. | Accepted |

## How to write an ADR

1. Copy the structure of an existing ADR.
2. Name the file `NNNN-short-title.md`, using the next free number.
3. Keep it to about one page: context, decision, and consequences.
4. Start with the status `Proposed`, and change it to `Accepted` when the change merges. Change it in the pull request that merges the ADR.
5. Add a row to the table in [Decisions](#decisions), with the title as a link and the decision in one line.

Don't edit an accepted ADR to change the decision. Write a new ADR that supersedes it, and change the old one's status to `Superseded by NNNN`.
