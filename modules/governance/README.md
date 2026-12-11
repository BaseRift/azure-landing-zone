# governance

This module builds the management group hierarchy, assigns the Azure Policy guardrails, and places the management and connectivity subscriptions in their groups under `alz-platform`. Deploy it last, after `10-management` and `20-connectivity`, because its policies need the Log Analytics workspace and the private DNS zones. See [ADR 0004](../../docs/adr/0004-governance-last.md).

It wraps the [`Azure/avm-ptn-alz`](https://registry.terraform.io/modules/Azure/avm-ptn-alz/azurerm/0.22.0) pattern module. A custom library in `lib/` trims the full Azure landing zone (ALZ) architecture to the BaseRift Landing Zone Accelerator design. See [ADR 0003](../../docs/adr/0003-trimmed-alz-library.md).

## What it creates

| Resource | Count | Why |
|---|---|---|
| Management groups | 11 | The hierarchy in [Management groups](../../docs/management-groups.md). |
| Policy assignments | 34 | The guardrails in [Policies](../../docs/policies.md). |
| Policy definitions and initiatives | About 190 | The ALZ custom definitions, deployed at `alz`. A definition does nothing until something assigns it. |
| Custom role definitions | 5 | The ALZ custom roles, deployed at `alz`. |
| Role assignments | About 45 | Give the policy assignments' managed identities the permissions to deploy and modify resources. Four of them, `ama_identity_operator`, are this layer's own: they let the VM monitoring policies attach the Azure Monitor Agent identity. See [ADR 0014](../../docs/adr/0014-vm-monitoring-through-policy.md). |
| Subscription placement | 2, plus one for each landing zone | Moves the management subscription into `alz-management`, the connectivity subscription into `alz-connectivity`, and each entry in `landing_zone_subscriptions` into its group. See [ADR 0008](../../docs/adr/0008-landing-zones-before-vending.md). |

Management groups, policy definitions, and policy assignments have no cost. The policies that would turn on paid services are removed or disabled.

The one cost this module causes is indirect. With `enable_vm_monitoring` on, the default, every VM in a landing zone or platform subscription sends logs to the workspace, and you pay for that ingestion. See the cost section in the [`management` module README](../management/README.md#cost).

Management groups and policy assignments don't support tags, so the tagging rule for other layers doesn't apply here.

## Key concepts

### The custom library

The `alz` provider builds the hierarchy from two libraries, which `providers.tf` references:

1. **The official ALZ library**, pinned to release `2026.11.0`. It holds the policy definitions, the assignments, and the standard archetypes.
2. **The project library in `lib/`**, which holds:
   - `alz-lite.alz_architecture_definition.yaml`: the eleven management groups and the archetype for each.
   - `root_lite.alz_archetype_override.yaml`: the library's `root` archetype, minus nine assignments, plus three custom assignments.
   - Ten `*_lite.alz_archetype_definition.yaml` files: allow-lists for the child groups.
   - Three custom assignments of built-in policies: `Allowed-Locations`, and `Deploy-Diag-AppService` and `Deploy-Diag-FunctionApp`, which fill a gap in `Deploy-Diag-LogsCat`.

An **archetype** is a named bundle of policy assignments, definitions, and roles. Each management group gets one or more archetypes.

### Override for the root, allow-lists for the rest

The root uses an override, because the library's `root` archetype also deploys every ALZ policy definition that the other groups depend on. Copying those names into a custom archetype would be fragile.

The child groups use allow-lists that name each assignment to keep. When you upgrade the library, a new release can't add assignments to them without a code change. With an override, every new assignment in the base archetype would arrive automatically.

### Why it needs the earlier layers

Some policies point at resources that earlier layers create, and `avm-ptn-alz` creates role assignments for the policy identities on those resources. Azure can't create a role assignment on a resource that doesn't exist.

| Policy | Needs | From |
|---|---|---|
| `Deploy-AzActivity-Log`, `Deploy-Diag-LogsCat`, `Deploy-Diag-AppService`, `Deploy-Diag-FunctionApp`, and `Deploy-MDFC-Config-H224` | The Log Analytics workspace | `10-management` |
| `Deploy-Private-DNS-Zones` | The private DNS zones | `20-connectivity` |
| `Deploy-VM-Monitoring` and `Deploy-VMSS-Monitoring` | The VM data collection rule and the Azure Monitor Agent identity | `10-management` |

So `main.tf` looks up these resources with data sources. If either layer isn't deployed, `terraform plan` fails early with `Resource not found`, before anything changes. See [ADR 0004](../../docs/adr/0004-governance-last.md).

The `alz` provider also needs every value to be known at plan time. A data source fits, because Terraform reads it during the plan.

### Known plan warning

`terraform plan` shows a warning from the `alz` provider about `Deploy-MCSB2-Monitoring`. It's a provider warning during the plan, not a message from Azure or a policy denial.

The warning names two policies inside the Microsoft cloud security benchmark v2 initiative:

| Reference ID | Built-in policy |
|---|---|
| `vM_UAI_DINE` | [Preview]: Configure Virtual Machines to use Built-In User-Assigned Managed Identity |
| `mDC_DfSQL_AddUserAssignedIdentity_VM` | Create and assign a built-in user-assigned managed identity |

Both policies *can* deploy a managed identity to VMs, so the provider tries to create role assignments for them. It needs the identity's resource ID to place those roles, and that's a parameter nobody sets, so it skips them and warns.

You can ignore it. The initiative fixes both policies to `AuditIfNotExists`, so they only report and never deploy, and they'd never use the skipped roles. The warning also says `This is a known limitation, please do not raise GitHub issues!` See [alzlib issue 189](https://github.com/Azure/alzlib/issues/189).

The provider flag `suppress_warning_policy_role_assignments` hides the warning, but it also hides future warnings of the same kind after a library upgrade. This module leaves the warning on.

### Private endpoint name resolution

`Deploy-Private-DNS-Zones` in `alz-corp` registers each new private endpoint in the hub's private DNS zones, in `rg-hub-dns-prod-plc-001`. This module's `main.tf` sets three default values for it: the connectivity subscription, that resource group, and the region. The policy builds each zone ID from them, and ignores the placeholder zone IDs in the rest of its parameters.

`avm-ptn-alz` adds about 50 role assignments for the policy, each scoped to one zone.

The policy also expects `polandcentral.data.privatelink.azurecr.io`, for the data endpoints of Azure Container Registry. `20-connectivity` doesn't create that zone. Add it there before a workload uses a private endpoint for Container Registry.

## Usage

Call the module from a root module that configures two providers:

- `azapi`, pinned to your tenant, because the module changes the tenant root group.
- `alz`, with two libraries: the ALZ library at a fixed release, and this module's `lib/` folder. Modules can't hold provider blocks, so the root sets this. See [ADR 0019](../../docs/adr/0019-versioned-modules-and-demo-example.md).

[`examples/demo/platform/30-governance`](../../examples/demo/platform/30-governance/) is a complete root, with the deploy and remediation steps. The paths in this example are relative to a root two folders below the repository root. Adjust them to where your root lives.

```hcl
provider "alz" {
  library_references = [
    { path = "platform/alz", ref = "2026.11.0" },
    { custom_url = "${path.root}/../../modules/governance/lib" },
  ]
}

module "governance" {
  source = "../../modules/governance"

  management_subscription_id   = var.management_subscription_id
  connectivity_subscription_id = var.connectivity_subscription_id
  security_contact_email       = "security@contoso.com"
  enable_vm_monitoring         = true
  enable_telemetry             = false
}
```

To use a release from another repository, set the module `source` to `git::https://github.com/BaseRift/azure-landing-zone.git//modules/governance?ref=<tag>`, and `custom_url` to `git::https://github.com/BaseRift/azure-landing-zone.git//modules/governance/lib?ref=<tag>`, with the same tag in both. The `alz` provider downloads `custom_url` with go-getter, the same way Terraform downloads modules. Also pass the tag as `library_ref`: the plan fails if it doesn't match the module's release. See [Use BaseRift for a deployment](../../docs/use-baserift.md#reference-a-release).

The module has no offline tests. The `alz` provider builds the policy assignments from the library and fetches built-in policy definitions from Azure, so a test without an Azure sign-in can't plan it.

## Per-customer settings

Each customer gets their own copy of the repository. Set these before the first plan:

1. **Your root's variable files:** the tenant, the subscription IDs, the security contact, and the allowed regions. In `examples/demo/`, the tenant and subscription IDs are in `shared.tfvars`.
2. **The root management group's display name:** the `display_name` of `alz` in this module's `lib/alz-lite.alz_architecture_definition.yaml`. The repository default is `BaseRift`. For a customer, use their name first, such as `Contoso (BaseRift)`, or just `Contoso` if they don't want the product name in their tenant.

The display name is the name everyone sees at the top of the hierarchy in the Azure portal. It can't be a Terraform variable, because `avm-ptn-alz` reads it only from the architecture file and has no input for it. Changing it later is safe: it's an in-place update, and the management group ID stays `alz`.

This is the one customer setting that lives inside a module. In a customer's clone, edit only that line: Git merges a release that changes other lines on its own. A deployment that references a release with a git `source` can't edit the file, so it gets the name `BaseRift`. See [ADR 0019](../../docs/adr/0019-versioned-modules-and-demo-example.md).

## Upgrade the ALZ library

1. Change `ref` in your root's `providers.tf` to the new release.
2. Run `terraform plan`, and read every change to the policy definitions and assignments.
3. Check the release notes for renamed or retired assignments, and update the allow-lists in `lib/` and the tables in `docs/policies.md`.
4. Check `Deploy-MDFC-Config-H224` for new paid Defender plans that default to on. See [Paid Defender plans](../../docs/policies.md#paid-defender-plans).
5. Check whether `avm-ptn-alz` now has an input for management group display names. If it does, replace the per-customer edit in the architecture file with a variable.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| alz | >= 0.22.1 |
| azapi | >= 2.12 |

## Providers

| Name | Version |
| ---- | ------- |
| azapi | >= 2.12 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| alz | Azure/avm-ptn-alz/azurerm | 0.22.0 |
| naming | ../naming | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_resource.ama_identity_operator](https://registry.terraform.io/providers/Azure/azapi/latest/docs/resources/resource) | resource |
| [azapi_client_config.current](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/client_config) | data source |
| [azapi_resource.ama_identity](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.log_analytics_workspace](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.private_dns_resource_group](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |
| [azapi_resource.vm_data_collection_rule](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| connectivity\_subscription\_id | ID of the connectivity subscription. This layer places it in the alz-connectivity management group. 20-connectivity deploys the hub network in it first. | `string` | n/a | yes |
| management\_subscription\_id | ID of the management subscription. This layer places it in the alz-management management group. 10-management creates the Log Analytics workspace in it before this layer runs. | `string` | n/a | yes |
| security\_contact\_email | Email address that Microsoft Defender for Cloud sends security alerts to. | `string` | n/a | yes |
| allowed\_locations | Azure regions where resources can be created. The built-in Allowed locations policy already exempts the global location. | `list(string)` | ```[ "polandcentral" ]``` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| enable\_vm\_monitoring | Assign Deploy-VM-Monitoring and Deploy-VMSS-Monitoring to alz-landingzones and alz-platform, so every VM sends performance data, Windows events, and Linux syslog to the central workspace. On by default, because a landing zone without VM logs can't support operations or security investigations. The agent, rule, and identity are free, but each VM adds Log Analytics ingestion cost. Needs the data collection rule and identity from 10-management. See docs/adr/0014. | `bool` | `true` | no |
| environment | Environment component of the platform resource names that policies refer to. | `string` | `"prod"` | no |
| instance | Three-digit instance component of the platform resource names that policies refer to. | `string` | `"001"` | no |
| landing\_zone\_subscriptions | Landing zone subscriptions to place, keyed by a short, stable name such as corp-example. management\_group is corp, online, or sandbox. Place a subscription here before you deploy anything into it, so its policies apply from the start. | ```map(object({ subscription_id = string management_group = string }))``` | `{}` | no |
| library\_ref | The git ref in the alz provider's custom\_url, such as v0.1.0, when the root loads this module's lib/ folder from a release. The plan fails when it doesn't match this module's release, so the policies always come from the same release as the code. Leave null when the root loads lib/ by a local path. | `string` | `null` | no |
| location | Azure region for the policy assignments' managed identities and the platform resources, for example, polandcentral. | `string` | `"polandcentral"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| baserift\_version | The BaseRift release this module belongs to, from the VERSION file at the repository root. |
| log\_analytics\_workspace\_id | Resource ID of the Log Analytics workspace that policies send logs to. It comes from 10-management. |
| management\_group\_resource\_ids | Resource IDs of the management groups, keyed by management group ID. |
| policy\_assignment\_resource\_ids | Resource IDs of the policy assignments, keyed by management group and assignment name. |
<!-- END_TF_DOCS -->
