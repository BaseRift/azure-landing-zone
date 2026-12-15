# 30-governance

This root deploys the governance layer of the demo: the management group hierarchy, the Azure Policy guardrails, and the subscription placements. Deploy it last of the platform layers, after `10-management` and `20-connectivity`.

The resources and their design are in [`modules/governance`](../../../../modules/governance/README.md), together with the policy library in [`modules/governance/lib`](../../../../modules/governance/lib/README.md). This root adds what a module can't hold:

- **The `alz` provider and its libraries.** `providers.tf` pins the ALZ library release and points `custom_url` at the module's `lib/` folder.
- **The tenant guard.** See [The tenant guard](#the-tenant-guard).
- **The remediation script,** in `scripts/`, which works on this deployment.

## The tenant guard

The `tenant_id` variable pins the `azapi` provider to one tenant. This layer changes the tenant root group, so it refuses to run against any other tenant, even if your Azure CLI has a different tenant selected.

## Prerequisites

- Terraform 1.9 or later.
- `10-management` deployed, so the Log Analytics workspace exists.
- `20-connectivity` deployed, so the private DNS zones exist.
- Azure CLI, signed in to the right tenant with `az login --tenant <tenant-id>`.
- Permissions to create management groups under the tenant root group, assign policies, and create role assignments on them. Owner on the tenant root group covers everything. See [Management group access](https://learn.microsoft.com/azure/governance/management-groups/overview#management-group-access).
- Owner on the management and connectivity subscriptions, to move them into their groups.

## Usage

1. Copy the example variables file, and fill in your values. The tenant and subscription IDs go in the shared file, `examples/demo/shared.tfvars`, so copy `shared.tfvars.example` there first if you haven't yet. See [ADR 0023](../../../../docs/adr/0023-hub-lookup-and-shared-settings.md).

   ```bash
   cd examples/demo/platform/30-governance
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Initialize, check, and plan:

   ```bash
   terraform init "-backend-config=../../backend.hcl"
   terraform fmt -recursive
   terraform validate
   terraform plan "-var-file=../../shared.tfvars" -out tfplan
   ```

3. Review the plan, then apply it:

   ```bash
   terraform apply tfplan
   ```

The first apply takes a while. The module waits between steps so that Azure can replicate new management groups and definitions.

## Run remediation after apply

`DeployIfNotExists` and `Modify` policies fix only resources that are created or updated after the assignment. For resources that already existed, such as the subscriptions themselves and the hub network from `20-connectivity`, run `scripts/policy-remediation.ps1` from this folder:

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

The script is safe to run again. See [Resources that already exist](../../../../docs/policies.md#resources-that-already-exist).

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| terraform | >= 1.9 |
| alz | ~> 0.22.1 |
| azapi | ~> 2.12 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| governance | ../../../../modules/governance | n/a |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| connectivity\_subscription\_id | ID of the connectivity subscription. | `string` | n/a | yes |
| management\_subscription\_id | ID of the management subscription. | `string` | n/a | yes |
| security\_contact\_email | Email address that Microsoft Defender for Cloud sends security alerts to. | `string` | n/a | yes |
| tenant\_id | ID of the Microsoft Entra tenant. Terraform refuses to run against any other tenant, because this layer changes the tenant root group. | `string` | n/a | yes |
| allowed\_locations | Azure regions where resources can be created. | `list(string)` | ```[ "polandcentral" ]``` | no |
| enable\_telemetry | Send AVM usage telemetry to Microsoft. Off by default, so no usage data leaves the tenant without an explicit opt-in. | `bool` | `false` | no |
| enable\_vm\_monitoring | Assign the VM monitoring policies. On by default. Each VM adds Log Analytics ingestion cost. | `bool` | `true` | no |
| environment | Environment component of the platform resource names that policies refer to. | `string` | `"prod"` | no |
| instance | Three-digit instance component of the platform resource names that policies refer to. | `string` | `"001"` | no |
| landing\_zone\_subscriptions | Landing zone subscriptions to place, keyed by a short, stable name. management\_group is corp, online, or sandbox. | ```map(object({ subscription_id = string management_group = string }))``` | `{}` | no |
| location | Azure region for the policy assignments' managed identities. | `string` | `"polandcentral"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| baserift\_version | The BaseRift release of the modules this deployment uses. |
| log\_analytics\_workspace\_id | Resource ID of the Log Analytics workspace that policies send logs to. |
| management\_group\_resource\_ids | Resource IDs of the management groups, keyed by management group ID. |
| policy\_assignment\_resource\_ids | Resource IDs of the policy assignments, keyed by management group and assignment name. |
<!-- END_TF_DOCS -->
