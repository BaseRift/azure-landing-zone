# Changelog

This file lists the changes in each BaseRift release. It follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and releases use [semantic versioning](https://semver.org/spec/v2.0.0.html). Before `v1.0.0`, a minor release can change module inputs, so read its notes before you upgrade.

A release is a git tag, such as `v0.1.0`, and the `VERSION` file holds the same number without the `v`. To use a release, see [Use BaseRift for a deployment](docs/use-baserift.md).

## [Unreleased]

## [0.1.0] - 2026-12-04

The first release. BaseRift ships as modules, with a demo deployment that calls them ([ADR 0019](docs/adr/0019-versioned-modules-and-demo-example.md)).

### Added

- `modules/bootstrap`: the pipeline identities for GitHub Actions, and optional state storage behind `create_state_storage`.
- `modules/management`: the Log Analytics workspace, and the data collection rule and identity for VM monitoring.
- `modules/connectivity`: the hub network and private DNS zones, with Azure Firewall, Azure Bastion, the VPN and ExpressRoute gateways, DNS Private Resolver, DDoS Protection, and Application Gateway behind flags that default to off.
- `modules/governance`: the management group hierarchy, the trimmed ALZ policy library in `lib/`, the subscription placements, and the `baserift_version` output. With `library_ref`, the plan fails when the library and the module come from different releases.
- `modules/subscription-vending` and `modules/naming`: landing zone spokes connected to the hub, and the shared CAF name parts.
- `examples/demo/`: thin roots for every layer, the `corp-example` landing zone, and the `corp-example-vm` sample workload.
