# Changelog

This file lists the changes in each release of the BaseRift Landing Zone Accelerator. It follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and releases use [semantic versioning](https://semver.org/spec/v2.0.0.html). Before `v1.0.0`, a minor release can change module inputs, so read its notes before you upgrade.

A release is a git tag, such as `v0.1.0`, and the `VERSION` file holds the same number without the `v`. To use a release, see [Use BaseRift for a deployment](docs/use-baserift.md).

## [Unreleased]

### Added

- `modules/hub-lookup`, a data-only module that reports the hub's firewall, gateway, VPN client range, and DNS Private Resolver. Landing zones use it to follow `20-connectivity`, so turning a hub feature off can't leave a spoke pointing at a missing gateway ([ADR 0023](docs/adr/0023-hub-lookup-and-shared-settings.md)).
- `examples/demo/shared.tfvars.example`: the tenant and subscription IDs for every layer, in one file. `deploy-all.ps1` and `destroy-all.ps1` pass it to each layer, and stop if a layer's `terraform.tfvars` sets the same variable.

### Changed

- `examples/demo/landing-zones/corp-example` follows the hub. `route_internet_through_hub_firewall` and `use_hub_gateway` default to `true` and apply only when the hub has the feature. `spoke_dns_mode` defaults to `auto`. `vpn_client_address_pool` is removed, because the spoke reads it from the hub gateway. Remove it from your `terraform.tfvars`, and move the tenant and subscription IDs to `examples/demo/shared.tfvars`.
- `modules/subscription-vending` doesn't change. Its inputs stay explicit.

## [0.1.1] - 2026-12-10

A maintenance release. It adds the license that `v0.1.0` didn't have, and fixes docs and examples before the repository goes public. No module input or output changed.

### Added

- The MIT License, and the GitHub files for a public repository in `.github/`: contribution guidelines, a security policy, code owners, and issue and pull request templates.

### Changed

- `modules/subscription-vending` sets only minimum provider versions, like the other modules, and keeps them in `versions.tf` ([ADR 0019](docs/adr/0019-versioned-modules-and-demo-example.md)).
- `examples/demo/bootstrap` takes a `tenant_id`, like every other root, so Terraform refuses to run against another tenant. Add it to your `terraform.tfvars`.
- The docs reference this public repository instead of placeholders, and need no Git credentials to reference a release.

- The README is shorter and written for someone deciding whether to use the accelerator, with a new architecture diagram. The deploy steps moved to [Deploy the demo](docs/deploy.md), and the maintainer steps moved to [Contributing](.github/CONTRIBUTING.md).
- The docs name this accelerator the BaseRift Landing Zone Accelerator. BaseRift is the family name ([ADR 0020](docs/adr/0020-brand-home-and-product-sites.md)).

### Fixed

- The example `terraform.tfvars.example` files use a different placeholder for each subscription, so the landing zone and governance examples pass validation after you set only the tenant.
- A broken link in the `governance` module README, and the included log retention in the `management` module README: 31 days, not 30.

### Removed

- The documentation site, its build script, and the `site-design` skill. The site now lives in its own repository, and builds from a clone of this one ([ADR 0021](docs/adr/0021-site-in-its-own-repository.md)). `scripts/ship.ps1` no longer builds it, so Pandoc and Node.js aren't prerequisites anymore.

## [0.1.0] - 2026-12-04

The first release. The accelerator ships as modules, with a demo deployment that calls them ([ADR 0019](docs/adr/0019-versioned-modules-and-demo-example.md)).

### Added

- `modules/bootstrap`: the pipeline identities for GitHub Actions, and optional state storage behind `create_state_storage`.
- `modules/management`: the Log Analytics workspace, and the data collection rule and identity for VM monitoring.
- `modules/connectivity`: the hub network and private DNS zones, with Azure Firewall, Azure Bastion, the VPN and ExpressRoute gateways, DNS Private Resolver, DDoS Protection, and Application Gateway behind flags that default to off.
- `modules/governance`: the management group hierarchy, the trimmed ALZ policy library in `lib/`, the subscription placements, and the `baserift_version` output. With `library_ref`, the plan fails when the library and the module come from different releases.
- `modules/subscription-vending` and `modules/naming`: landing zone spokes connected to the hub, and the shared CAF name parts.
- `examples/demo/`: thin roots for every layer, the `corp-example` landing zone, and the `corp-example-vm` sample workload.

[Unreleased]: https://github.com/BaseRift/azure-landing-zone/compare/v0.1.1...HEAD
[0.1.1]: https://github.com/BaseRift/azure-landing-zone/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/BaseRift/azure-landing-zone/releases/tag/v0.1.0
