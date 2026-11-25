# 20-governance

The governance layer builds the management group hierarchy, assigns the Azure Policy guardrails, and places the management and connectivity subscriptions in their groups under `alz-platform`. Deploy it after `10-management`, because it needs the Log Analytics workspace.

It wraps the [`Azure/avm-ptn-alz`](https://registry.terraform.io/modules/Azure/avm-ptn-alz/azurerm/0.22.0) pattern module. A custom library in `lib/` trims the full Azure landing zone (ALZ) architecture to the ALZ-lite design. See [ADR 0003](../../docs/adr/0003-trimmed-alz-library.md).

## What it creates

| Resource | Count | Why |
|---|---|---|
| Management groups | 11 | The hierarchy in [Management groups](../../docs/management-groups.md). |
| Policy assignments | 28 | The guardrails in [Policies](../../docs/policies.md). |
| Policy definitions and initiatives | About 190 | The ALZ custom definitions, deployed at `alz`. A definition does nothing until something assigns it. |
| Custom role definitions | 5 | The ALZ custom roles, deployed at `alz`. |
| Role assignments | About 35 | Give the policy assignments' managed identities the permissions to deploy and modify resources. |
| Subscription placement | 2 | Moves the management subscription into `alz-management` and the connectivity subscription into `alz-connectivity`. Subscription vending places workload subscriptions. |

Everything in this layer is free. Management groups, policy definitions, and policy assignments have no cost. The policies that would turn on paid services are removed or disabled.

Management groups and policy assignments don't support tags, so the tagging rule for other layers doesn't apply here.

## Key concepts

### The custom library

The `alz` provider builds the hierarchy from two libraries, which `providers.tf` references:

1. **The official ALZ library**, pinned to release `2026.11.0`. It holds the policy definitions, the assignments, and the standard archetypes.
2. **The project library in `lib/`**, which holds:
   - `alz-lite.alz_architecture_definition.yaml`: the eleven management groups and the archetype for each.
   - `root_lite.alz_archetype_override.yaml`: the library's `root` archetype, minus nine assignments, plus `Allowed-Locations`.
   - Ten `*_lite.alz_archetype_definition.yaml` files: allow-lists for the child groups.
   - `Allowed-Locations.alz_policy_assignment.json`: the only custom assignment.

An **archetype** is a named bundle of policy assignments, definitions, and roles. Each management group gets one or more archetypes.

### Override for the root, allow-lists for the rest

The root uses an override, because the library's `root` archetype also deploys every ALZ policy definition that the other groups depend on. Copying those names into a custom archetype would be fragile.

The child groups use allow-lists that name each assignment to keep. When you upgrade the library, a new release can't add assignments to them without a code change. With an override, every new assignment in the base archetype would arrive automatically.

### Why it needs 10-management first

Three assignments send logs to the Log Analytics workspace that `10-management` creates. The workspace ID is a policy parameter. Some of the policy identities' role assignments are also created on the workspace itself, and Azure can't create a role assignment on a resource that doesn't exist.

So `main.tf` looks the workspace up with a data source. If `10-management` isn't deployed, `terraform plan` fails early with `Resource not found`, before anything changes. See [ADR 0004](../../docs/adr/0004-management-before-governance.md).

The `alz` provider also needs every value to be known at plan time. A data source fits, because Terraform reads it during the plan.

### The tenant guard

The `tenant_id` variable pins the `azapi` provider to one tenant. This layer changes the tenant root group, so it refuses to run against any other tenant, even if your Azure CLI has a different tenant selected.

### Known plan warning

`terraform plan` shows a warning from the `alz` provider about `Deploy-MCSB2-Monitoring`. It's a provider warning during the plan, not a message from Azure or a policy denial.

The warning names two policies inside the Microsoft cloud security benchmark v2 initiative:

| Reference ID | Built-in policy |
|---|---|
| `vM_UAI_DINE` | [Preview]: Configure Virtual Machines to use Built-In User-Assigned Managed Identity |
| `mDC_DfSQL_AddUserAssignedIdentity_VM` | Create and assign a built-in user-assigned managed identity |

Both policies *can* deploy a managed identity to VMs, so the provider tries to create role assignments for them. It needs the identity's resource ID to place those roles, and that's a parameter nobody sets, so it skips them and warns.

You can ignore it. The initiative fixes both policies to `AuditIfNotExists`, so they only report and never deploy, and they'd never use the skipped roles. The warning also says `This is a known limitation, please do not raise GitHub issues!` See [alzlib issue 189](https://github.com/Azure/alzlib/issues/189).

The provider flag `suppress_warning_policy_role_assignments` hides the warning, but it also hides future warnings of the same kind after a library upgrade. This layer leaves the warning on.

## Prerequisites

- Terraform 1.9 or later.
- `10-management` deployed, so the Log Analytics workspace exists.
- Azure CLI, signed in to the right tenant with `az login --tenant <tenant-id>`.
- Permissions to create management groups under the tenant root group, assign policies, and create role assignments on them. Owner on the tenant root group covers everything. See [Management group access](https://learn.microsoft.com/azure/governance/management-groups/overview#management-group-access).
- Owner on the management and connectivity subscriptions, to move them into their groups.

## Usage

1. Copy the example variables file, and fill in your values:

   ```bash
   cd platform/20-governance
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init
   terraform fmt -recursive
   terraform validate
   terraform plan -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

The first apply takes a while. The module waits between steps so that Azure can replicate new management groups and definitions.

### Run remediation after apply

`DeployIfNotExists` and `Modify` policies fix only resources that are created or updated after the assignment. For resources that already existed, such as the subscriptions themselves, run `scripts/policy-remediation.ps1` from this folder:

1. Wait about 30 minutes after the apply, so that Azure Policy finishes its first compliance scan.
2. See what the script would do:

   ```powershell
   ./scripts/policy-remediation.ps1 -WhatIf
   ```

3. Create the remediation tasks:

   ```powershell
   ./scripts/policy-remediation.ps1
   ```

4. Follow the tasks in the Azure portal under **Policy** > **Remediation** > **Remediation tasks**.

The script is safe to run again. See [Resources that already exist](../../docs/policies.md#resources-that-already-exist).

### Upgrade the ALZ library

1. Change `ref` in `providers.tf` to the new release.
2. Run `terraform plan`, and read every change to the policy definitions and assignments.
3. Check the release notes for renamed or retired assignments, and update the allow-lists in `lib/` and the tables in `docs/policies.md`.
4. Check `Deploy-MDFC-Config-H224` for new paid Defender plans that default to on. See [Paid Defender plans](../../docs/policies.md#paid-defender-plans).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| alz | ~> 0.22.1 |
| azapi | ~> 2.12 |

## Providers

| Name | Version |
| ---- | ------- |
| azapi | 2.13.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| alz | Azure/avm-ptn-alz/azurerm | 0.22.0 |
| naming | ../../modules/naming | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [azapi_client_config.current](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/client_config) | data source |
| [azapi_resource.log_analytics_workspace](https://registry.terraform.io/providers/Azure/azapi/latest/docs/data-sources/resource) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| connectivity\_subscription\_id | ID of the connectivity subscription. This layer places it in the alz-connectivity management group. 30-connectivity deploys the hub network in it later. | `string` | n/a | yes |
| management\_subscription\_id | ID of the management subscription. This layer places it in the alz-management management group. 10-management creates the Log Analytics workspace in it before this layer runs. | `string` | n/a | yes |
| security\_contact\_email | Email address that Microsoft Defender for Cloud sends security alerts to. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant to build the management group hierarchy in. Terraform refuses to run against any other tenant. | `string` | n/a | yes |
| allowed\_locations | Azure regions where resources can be created. The built-in Allowed locations policy already exempts the global location. | `list(string)` | ```[ "polandcentral" ]``` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. See https://aka.ms/avm/telemetryinfo. | `bool` | `false` | no |
| environment | Environment component of the platform resource names that policies refer to. | `string` | `"prod"` | no |
| instance | Three-digit instance component of the platform resource names that policies refer to. | `string` | `"001"` | no |
| location | Azure region for the policy assignments' managed identities and the platform resources, for example, polandcentral. | `string` | `"polandcentral"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| log\_analytics\_workspace\_id | Resource ID of the Log Analytics workspace that policies send logs to. It comes from 10-management. |
| management\_group\_resource\_ids | Resource IDs of the management groups, keyed by management group ID. |
| policy\_assignment\_resource\_ids | Resource IDs of the policy assignments, keyed by management group and assignment name. |
<!-- END_TF_DOCS -->
