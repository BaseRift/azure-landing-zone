# naming

This module builds the shared parts of CAF resource names, so every layer uses the same region codes and the same rules. It holds the only copy of the region code map.

It creates no Azure resources and uses no providers. It doesn't wrap an AVM module.

## How names are built

Names follow the pattern in [ADR 0001](../../docs/adr/0001-naming-convention.md):

```
<type>-<workload>-<env>-<region>-<instance>
```

This module returns the `<env>-<region>-<instance>` part as `name_suffix`. Each layer adds the type and the workload in its own `locals`, because those parts differ for each resource.

Storage accounts can't contain hyphens, so they use `region_code` directly.

## Example

```hcl
module "naming" {
  source = "../../modules/naming"

  location    = var.location
  environment = var.environment
  instance    = var.instance
}

locals {
  resource_group_name = "rg-management-${module.naming.name_suffix}" # rg-management-prod-plc-001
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

## Outputs

| Name | Description |
| ---- | ----------- |
| name\_suffix | The `<env>-<region>-<instance>` part of a CAF name, for example, `prod-plc-001`. Put the type and workload in front of it. |
| region\_code | Three-letter code for the region, for example, `plc`. |
<!-- END_TF_DOCS -->
