# Custom ALZ library

This folder holds the configuration files that the `alz` provider reads to build the management group hierarchy of the BaseRift Landing Zone Accelerator. They aren't Terraform code. They use the library format that Microsoft's ALZ tools share, and `avm-ptn-alz` turns them into Azure resources.

File and archetype names end in `_lite`, because each one is a trimmed copy of the library archetype with the same base name, such as `corp_lite` for `corp`. The names never reach Azure.

The provider loads two libraries, which `../providers.tf` references:

1. **Microsoft's ALZ library** at release `2026.11.0`. It holds the policy definitions, the policy assignments, and the standard archetypes.
2. **This folder.** It picks what to use from Microsoft's library.

The provider accepts JSON or YAML. Microsoft's library uses JSON. The files here use YAML, because they're short lists that you edit by hand.

## How the files link

The files form three levels. Each level points to the next by name:

```
alz-lite.alz_architecture_definition.yaml        Which management groups exist,
│                                                  and which archetype each one gets
│   alz-platform  →  platform_lite
│
└── platform_lite.alz_archetype_definition.yaml  Which policy assignments the
    │                                              archetype contains
    │   - Enforce-GR-KeyVault
    │   - Enforce-Subnet-Private
    │
    └── Enforce-GR-KeyVault                      What the assignment does
                                                   (a file in Microsoft's library)
```

### Architecture definition

`alz-lite.alz_architecture_definition.yaml` lists the eleven management groups, the parent of each, and the archetype each one gets. `main.tf` selects it with `architecture_name = "alz-lite"`.

### Archetypes

An archetype is a named bundle of policy assignments. Each management group gets one. This folder uses two styles:

| Style | File pattern | Used for | How it works |
|---|---|---|---|
| Definition | `*_lite.alz_archetype_definition.yaml` | The ten child groups | An allow-list: it names every assignment to keep. A library upgrade can't add assignments without a code change. |
| Override | `root_lite.alz_archetype_override.yaml` | The `alz` root group | A change list: it starts from Microsoft's `root` archetype, removes nine assignments, and adds three. Microsoft's `root` archetype also deploys the policy definitions that the other groups need. |

[ADR 0003](../../../docs/adr/0003-trimmed-alz-library.md) explains why.

### Policy assignments

Each name in an archetype points to a policy assignment file. Most of them come from Microsoft's library. This folder has three custom assignments of built-in policies:

- `Allowed-Locations.alz_policy_assignment.json`, because Microsoft's library doesn't restrict regions.
- `Deploy-Diag-AppService.alz_policy_assignment.json` and `Deploy-Diag-FunctionApp.alz_policy_assignment.json`, because `Deploy-Diag-LogsCat` doesn't cover App Service apps or Function Apps. See [ADR 0016](../../../docs/adr/0016-app-service-diagnostics-through-policy.md).

The values in these files are placeholders. `main.tf` sets the real list of regions from the `allowed_locations` variable, and the real workspace ID from its workspace lookup.

## Common changes

| You want to | Do this |
|---|---|
| Add or drop a policy on a management group | Add or remove a line in that group's `*_lite` archetype file. Update [Policies](../../../docs/policies.md). |
| Add a management group | Add it to `alz-lite.alz_architecture_definition.yaml`, and create an archetype file for it. Update [Management groups](../../../docs/management-groups.md). |
| Change a policy parameter, such as the allowed regions | Don't edit this folder. Use `policy_assignments_to_modify` or `policy_default_values` in `main.tf`, or a variable in `terraform.tfvars`. |
| Upgrade Microsoft's library | Follow [Upgrade the ALZ library](../README.md#upgrade-the-alz-library). |

After every change, run `terraform plan`, and check the number of policy assignments on each management group.

## Learn more

- [Azure Landing Zones Library documentation](https://azure.github.io/Azure-Landing-Zones-Library/)
- [Archetype overrides](https://azure.github.io/Azure-Landing-Zones-Library/assets/archetype-overrides/)
