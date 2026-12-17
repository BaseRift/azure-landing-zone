# Changelog

This file lists the changes in each release of the BaseRift Landing Zone Accelerator. It follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and releases use [semantic versioning](https://semver.org/spec/v2.0.0.html). Before `v1.0.0`, a minor release can change module inputs, so read its notes before you upgrade.

A release is a git tag, such as `v0.2.0`, and the `VERSION` file holds the same number without the `v`. To use a release, see [Use BaseRift for a deployment](docs/use-baserift.md). Versions 0.1.0 and 0.1.1 came before this public repository, so they have no tags here.

## [Unreleased]

### Added

- CI scans the Terraform code, the AVM modules it calls, and the workflows with Checkov. `.checkov.yaml` holds the settings, and `modules/bootstrap` skips six checks on the state storage account, each with its reason in the code ([ADR 0030](docs/adr/0030-checkov-for-iac-scanning.md)).

### Changed

- The Deploy all workflow runs a plan job and an apply job for each layer, through the new `deploy-layer.yml`. Plans now sign in as the `plan` identity, with `Reader`, instead of `apply`. If you copied `deploy-all.yml`, copy both files ([ADR 0031](docs/adr/0031-deploy-all-jobs-per-layer.md)).
- The Destroy all workflow destroys every layer except bootstrap, with a plan job and a destroy job for each, through the new `destroy-layer.yml`. It no longer has a checkbox for each layer, and it plans each layer right before it destroys it, instead of planning them all first. If you copied `destroy-all.yml`, copy both files ([ADR 0032](docs/adr/0032-destroy-all-jobs-per-layer.md)).

### Removed

- The Plan and Apply workflows. To see the changes without applying them, run Deploy all with the new `plan_only` checkbox. The run that applies makes new plans, instead of using the ones you read ([ADR 0033](docs/adr/0033-plan-only-mode-in-deploy-all.md)).

## [0.3.0] - 2026-12-15

Every layer except bootstrap now keeps its state in Azure Storage, and four GitHub Actions workflows deploy the layers with no secrets, as examples for your own repository. `modules/bootstrap` and the demo layers change, so read the **Changed** notes before you upgrade.

### Added

- `modules/bootstrap` gives the pipeline identities their roles: `Reader` for `plan` and `Owner` for `apply`, at the Tenant Root Group. Set `assign_pipeline_roles = false` to assign them another way. Applying it needs the right to assign roles at the Tenant Root Group, for example through elevated access ([ADR 0024](docs/adr/0024-manual-deployment-workflows.md)).
- A `github_oidc_subjects` output in `modules/bootstrap`, to compare with the subject in a failed sign-in.
- Four manual GitHub Actions workflows in `.github/workflows/`, as examples for your own repository: Plan, Apply, Deploy all, and Destroy all. They sign in through OIDC as the bootstrap identities, with no secrets. See [Deploy with GitHub Actions](docs/deploy.md#deploy-with-github-actions) ([ADR 0027](docs/adr/0027-publish-the-deployment-workflows.md)).

### Changed

- **Breaking:** `modules/bootstrap` replaces `github_org` and `github_repo` with `github_subject_prefix`, and takes a new required `tenant_id`. GitHub repositories created after July 15, 2026 send OIDC subjects with owner and repository IDs, so the subjects bootstrap built never matched. Read the prefix with `gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix`.
- **Breaking:** the `plan` identity trusts `ref:refs/heads/main` instead of `pull_request`, because the plan workflow runs only from `main`.
- **Breaking:** every layer in `examples/demo` except bootstrap keeps its state in the bootstrap storage account. Each `providers.tf` has a `backend "azurerm"` block with the layer's own `key`, and `examples/demo/backend.hcl` names the account. Copy `backend.hcl.example` to `backend.hcl`, and run `terraform init "-backend-config=../../backend.hcl"`. If a layer already has resources in local state, add `-migrate-state` to copy them across. `deploy-all.ps1` and `destroy-all.ps1` pass the file for you ([ADR 0024](docs/adr/0024-manual-deployment-workflows.md)).

## [0.2.0] - 2026-12-13

The first public release. Landing zones now follow the hub's features, every layer reads the tenant and subscription IDs from one file, and the example VM is an opt-in. The `corp-example` landing zone drops an input, so read the **Changed** notes before you upgrade.

### Added

- `modules/hub-lookup`, a data-only module that reports the hub's firewall, gateway, VPN client range, and DNS Private Resolver. Landing zones use it to follow `20-connectivity`, so turning a hub feature off can't leave a spoke pointing at a missing gateway ([ADR 0023](docs/adr/0023-hub-lookup-and-shared-settings.md)).
- `examples/demo/shared.tfvars.example`: the tenant and subscription IDs for every layer, in one file. `deploy-all.ps1` and `destroy-all.ps1` pass it to each layer, and stop if a layer's `terraform.tfvars` sets the same variable.
- `enable_vm` in `examples/demo/workloads/corp-example-vm`. The example VM costs about USD 140 a month while it runs, so it's off by default, and the workload then creates only its resource group and role assignments. Set `enable_vm = true` to keep the VM.
- CI checks on each pull request, with no Azure sign-in: `terraform fmt -check`, `terraform validate` on every root, TFLint, `terraform test`, Vale, and the policy docs check.

### Changed

- `examples/demo/landing-zones/corp-example` follows the hub. `route_internet_through_hub_firewall` and `use_hub_gateway` default to `true` and apply only when the hub has the feature. `spoke_dns_mode` defaults to `auto`. `vpn_client_address_pool` is removed, because the spoke reads it from the hub gateway. Remove it from your `terraform.tfvars`, and move the tenant and subscription IDs to `examples/demo/shared.tfvars`.
- `modules/subscription-vending` doesn't change. Its inputs stay explicit.
- The README is written for small and growing companies, and the roadmap lists features only.

### Removed

- The release steps in [Use BaseRift for a deployment](docs/use-baserift.md). The maintainers make releases, and the page is for people who deploy the accelerator.

## 0.1.1 - 2026-12-10

A maintenance release. It adds the license that `v0.1.0` didn't have, and fixes docs and examples before the repository goes public. No module input or output changed.

### Added

- The MIT License.

### Changed

- `modules/subscription-vending` sets only minimum provider versions, like the other modules, and keeps them in `versions.tf` ([ADR 0019](docs/adr/0019-versioned-modules-and-demo-example.md)).
- `examples/demo/bootstrap` takes a `tenant_id`, like every other root, so Terraform refuses to run against another tenant. Add it to your `terraform.tfvars`.
- The docs reference this public repository instead of placeholders, and need no Git credentials to reference a release.

- The README is shorter and written for someone deciding whether to use the accelerator, with a new architecture diagram. The deploy steps moved to [Deploy the demo](docs/deploy.md), and the maintainer steps moved to the contribution guidelines.
- The docs name this accelerator the BaseRift Landing Zone Accelerator. BaseRift is the family name ([ADR 0020](docs/adr/0020-brand-home-and-product-sites.md)).

### Fixed

- The example `terraform.tfvars.example` files use a different placeholder for each subscription, so the landing zone and governance examples pass validation after you set only the tenant.
- A broken link in the `governance` module README, and the included log retention in the `management` module README: 31 days, not 30.

### Removed

- The documentation site, its build script, and the `site-design` skill. The site now lives in its own repository, and builds from a clone of this one ([ADR 0021](docs/adr/0021-site-in-its-own-repository.md)). No script here builds it anymore, so Pandoc and Node.js aren't prerequisites anymore.

## 0.1.0 - 2026-12-04

The first release. The accelerator ships as modules, with a demo deployment that calls them ([ADR 0019](docs/adr/0019-versioned-modules-and-demo-example.md)).

### Added

- `modules/bootstrap`: the pipeline identities for GitHub Actions, and optional state storage behind `create_state_storage`.
- `modules/management`: the Log Analytics workspace, and the data collection rule and identity for VM monitoring.
- `modules/connectivity`: the hub network and private DNS zones, with Azure Firewall, Azure Bastion, the VPN and ExpressRoute gateways, DNS Private Resolver, DDoS Protection, and Application Gateway behind flags that default to off.
- `modules/governance`: the management group hierarchy, the trimmed ALZ policy library in `lib/`, the subscription placements, and the `baserift_version` output. With `library_ref`, the plan fails when the library and the module come from different releases.
- `modules/subscription-vending` and `modules/naming`: landing zone spokes connected to the hub, and the shared CAF name parts.
- `examples/demo/`: thin roots for every layer, the `corp-example` landing zone, and the `corp-example-vm` sample workload.

[Unreleased]: https://github.com/BaseRift/azure-landing-zone/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/BaseRift/azure-landing-zone/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/BaseRift/azure-landing-zone/releases/tag/v0.2.0
