# 0001: Naming convention

- **Status:** Accepted
- **Date:** 2026-11-14

## Context

Azure resource names are hard to change. To rename most resources, you must delete and re-create them. A consistent pattern tells you what a resource is, which workload owns it, and where it runs, without opening it.

Microsoft's Cloud Adoption Framework (CAF) recommends this order of components in [Define your naming convention](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming):

1. Resource type, as an abbreviation from [Abbreviation recommendations for Azure resources](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations)
2. Workload, application, or project
3. Environment
4. Region
5. Instance

CAF doesn't publish official short codes for regions.

## Decision

Use the CAF pattern with no organization prefix:

```
<type>-<workload>-<env>-<region>-<instance>
```

| Component | Values | Example |
|---|---|---|
| Type | CAF abbreviation | `rg`, `id`, `vnet`, `log`, `afw` |
| Workload | Short, lowercase name | `bootstrap`, `hub`, `github-plan` |
| Environment | `prod`, `dev`, `test` | `prod` |
| Region | Short code from the table below | `plc` |
| Instance | Three digits | `001` |

Examples: `rg-bootstrap-prod-plc-001`, `id-github-apply-prod-plc-001`, and `vnet-hub-prod-plc-001`.

### Instance

The instance follows the CAF definition: "The instance count for a specific resource, to differentiate it from other resources that have the same naming convention and naming components." See [Define your naming convention](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-naming).

Each layer's `instance` variable is the first number. When a module creates several resources of one type, it counts up from there. For example, an active-active VPN gateway has two public IPs: `-001` and `-002` for `instance = "001"`, or `-002` and `-003` for `instance = "002"`. The names stay unique, because the resource group name carries the layer's instance too.

### Region codes

We define our own three-letter codes, because CAF doesn't provide them. The shared [`modules/naming`](../../modules/naming/README.md) module holds the only copy of the map.

| Region | Code |
|---|---|
| Poland Central | `plc` |
| West Europe | `weu` |
| North Europe | `neu` |
| Sweden Central | `sdc` |
| Germany West Central | `gwc` |
| UK South | `uks` |
| East US 2 | `eus2` |

East US 2 is the one four-letter code: `eus` would clash with East US, and the documentation site needs East US 2. See [ADR 0013](0013-documentation-site.md).

> [!NOTE]
> `modules/naming` no longer has `eus2`, because no layer deploys outside Europe. See [ADR 0017](0017-documentation-site-outside-the-landing-zone.md).

### Exceptions

- **Storage account** names can have only 3 to 24 lowercase letters and numbers, and must be globally unique. Drop the hyphens and the instance, and add a random four-character suffix: `sttfstateprodplc` plus, for example, `x7k2`.
- **Management groups** have no region or environment. Their IDs must be unique in the tenant, so they use a short organization prefix: `alz`, `alz-platform`, and `alz-corp`.

Every layer builds names in `locals`, never inline in a resource block.

### Where code builds names

CAF defines the pattern, but not where code builds it. This split is the project's own choice:

- `modules/naming` holds the parts that must match everywhere: the resource type abbreviations (`abbreviations`), the region code, the `<env>-<region>-<instance>` suffix, and the names of platform resources that another layer looks up by name (`platform_names`).
- Each layer puts the type, its workload, and the suffix together for its own resources in its `locals`. Only that layer knows its resources, so a central list of every name would couple all layers to one module.

> [!NOTE]
> The names of a landing zone's spoke network are also looked up by another layer: workloads find their spoke by name. So `modules/naming` returns them as `spoke_names`, and its tests pin them.

### Type abbreviations

Layers read the type from `module.naming.abbreviations` instead of typing it, for example, `"${local.abbr.virtual_network}-hub-..."`. A mistyped key fails at `terraform validate`, but a mistyped string creates a wrongly named resource, and you can't rename most resources. The cost is longer, harder-to-read name expressions.

Most values come from CAF's [abbreviation recommendations](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/resource-abbreviations). CAF has no abbreviation for these types, so they're this project's choice:

| Type | Abbreviation |
|---|---|
| DDoS protection plan | `ddos` |
| DNS security policy | `dnspol` |
| DNS domain list | `dnsdl` |
| IP configuration | `ipconfig` |
| Private DNS zone virtual network link | `vnetlink` |

A child resource's name starts with its own type, followed by its parent's type, for example, `pip-afw-hub-prod-plc-001` for the firewall's public IP.

### Alternatives considered

Two widely used tools generate CAF names. This project builds names in `locals` with a small `modules/naming` module instead:

| Tool | Why not |
|---|---|
| [`aztfmod/azurecaf`](https://registry.terraform.io/providers/aztfmod/azurecaf/latest) provider | It's a third-party provider in every layer. The AVM specification says that "third-party providers MUST NOT be used by any AVM Terraform module." See [TFFR3](https://azure.github.io/Azure-Verified-Modules/spec/TFFR3/). |
| [`Azure/naming/azurerm`](https://registry.terraform.io/modules/Azure/naming/azurerm/latest) module | It's pre-1.0 and not an AVM module, so it needs pinning and upgrades. For this project's names, it returns the same strings that one line in `locals` builds. |

Both tools have the same two gaps:

- **No region codes.** CAF doesn't define short region codes, and neither tool knows `polandcentral` is `plc`. The map in `modules/naming` would stay anyway.
- **No templates.** Some modules number their own resources, such as `avm-ptn-alz-connectivity-hub-and-spoke-vnet` with its `${sequence}` placeholder. Both tools return finished names, not templates.

Their strength is checking names against Azure's length and character limits, and generating globally unique names. This project needs that only for the state storage account in `bootstrap`, which handles it with `random_string`. Revisit this choice if many workload modules need resources with strict limits, such as Key Vault, storage accounts, or container registries.

## Consequences

- Names follow published Microsoft guidance, so anyone who knows CAF can read them.
- Names are longer than a minimal scheme, but well within the limits of the resources we use.
- Every layer gets its region codes from `modules/naming`, so a new region needs one change in one place.
- The prefix-free pattern assumes one organization per tenant. A consultancy deployment into a customer's tenant fits this, because each customer has their own tenant.
