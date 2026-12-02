# naming

This module builds the shared parts of CAF resource names, so every layer uses the same region codes and the same rules. It holds the only copy of the region code map.

It creates no Azure resources and uses no providers. It doesn't wrap an AVM module.

## How names are built

Names follow the pattern in [ADR 0001](../../docs/adr/0001-naming-convention.md):

```
<type>-<workload>-<env>-<region>-<instance>
```

This module returns the type abbreviations as `abbreviations`, and the `<env>-<region>-<instance>` part as `name_suffix`. Each layer puts the type, the workload, and the suffix together in its own `locals`, because the workload differs for each resource.

Read the type from `abbreviations` instead of typing it. A mistyped key fails at `terraform validate`, but a mistyped string creates a wrongly named resource. Most values come from CAF. The rest are this project's choice, for types CAF doesn't list. See [ADR 0001](../../docs/adr/0001-naming-convention.md#type-abbreviations).

Storage accounts can't contain hyphens, so they use `region_code` directly.

Two more outputs cover special cases:

- `name_suffix_without_instance` returns `<env>-<region>` for name templates where a module adds the instance itself, such as the hub module's `${sequence}`.
- `platform_names` returns the names of platform resources that other layers look up by name, including the hub's virtual network, firewall, and DNS resolver. The layer that creates the resource and the layers that look it up both read the name from here, so they can't drift apart.
- `spoke_names` returns the names of a landing zone's spoke network, when you set `landing_zone`. `modules/subscription-vending` creates the resources with these names, and workloads look them up. Pass the subnet keys in `subnet_keys` to get a subnet, NSG, and route table name for each, for example, `module.naming.spoke_names.subnets["app"].subnet`.

## Tests

`tests/unit.tftest.hcl` pins every shared name, and checks that the variables reject bad values. The module has no providers, so the tests need no Azure sign-in. Run them from this folder:

```bash
terraform init
terraform test
```

`scripts/ship.ps1` runs them when a change touches `modules/`.

## Example

```hcl
module "naming" {
  source = "../../modules/naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

locals {
  abbr = module.naming.abbreviations

  # rg-billing-prod-plc-001
  resource_group_name = "${local.abbr.resource_group}-billing-${module.naming.name_suffix}"
}
```

## Add a region

1. Add the region and its three-letter code to `region_codes` in `main.tf`.
2. Add the same row to the region table in ADR 0001.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| environment | Environment component of resource names. | `string` | n/a | yes |
| instance | Three-digit instance component of resource names. | `string` | n/a | yes |
| location | Azure region, for example, polandcentral. | `string` | n/a | yes |
| landing\_zone | Name of a landing zone, for example, `corp`. The module then returns the names of its spoke network. Leave it `null` in layers that don't need them. | `string` | `null` | no |
| subnet\_keys | Subnet keys of the landing zone, for example, `["app"]`. The module returns a subnet, NSG, and route table name for each key. | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| abbreviations | Resource type part of a CAF name, keyed by resource type, for example, `abbreviations.virtual_network` is `vnet`. Most values come from CAF. The rest are this project's choice, for types CAF doesn't list. |
| name\_suffix | The `<env>-<region>-<instance>` part of a CAF name, for example, `prod-plc-001`. Put the type and workload in front of it. |
| name\_suffix\_without\_instance | The `<env>-<region>` part of a CAF name, for example, `prod-plc`. Use it in name templates where a module adds the instance itself, such as `${sequence}`. |
| platform\_names | Names of platform resources that other layers look up by name: `management_resource_group`, `log_analytics_workspace`, `vm_data_collection_rule`, `ama_managed_identity`, `hub_resource_group`, `hub_dns_resource_group`, `hub_virtual_network`, `hub_firewall`, and `hub_dns_resolver`. |
| region\_code | Three-letter code for the region, for example, `plc`. |
| spoke\_names | Names of the spoke network of the landing zone you set, or `null` when you set none. `subnets` holds the subnet, NSG, and route table names for each subnet key. |
<!-- END_TF_DOCS -->
