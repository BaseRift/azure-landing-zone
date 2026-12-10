# Deploy the demo

This guide deploys the BaseRift Landing Zone Accelerator's demo, `examples/demo/`, from your own machine. To run one layer at a time instead, see [Terraform commands](terraform-commands.md). To use the accelerator for your own company, see [Use BaseRift for a deployment](use-baserift.md).

## What you need

- A Microsoft Entra ID tenant, and permission to create management groups, policy assignments, and role assignments under the tenant root group. Owner on the tenant root group covers all three. See [`30-governance`](../examples/demo/platform/30-governance/README.md).
- At least three subscriptions: management, connectivity, and one for each landing zone. See [Subscriptions](subscriptions.md).
- Owner on each subscription, for the person or pipeline that deploys.
- [Terraform](https://developer.hashicorp.com/terraform/install) 1.11 or later and the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli). On Windows:

  ```powershell
  winget install Hashicorp.Terraform
  winget install Microsoft.AzureCLI
  ```

The deploy adds monthly cost. See [What it costs](../README.md#what-it-costs).

## Get started

1. Sign in to your tenant, and select the subscription:

   ```bash
   az login --tenant <tenant-id-or-domain>
   az account set --subscription <subscription-id>
   ```

2. Deploy [`bootstrap`](../examples/demo/bootstrap/README.md). It keeps its own local state, and the deploy script leaves it alone.
3. In each layer that you want, copy `terraform.tfvars.example` to `terraform.tfvars`, and fill in your values.
4. [Deploy the layers](#deploy-every-layer) in order.

## Deploy every layer

```powershell
./scripts/deploy-all.ps1
```

The script deploys every layer that has a `terraform.tfvars` file, in dependency order: `10-management`, `20-connectivity`, `30-governance`, landing zones, and then workloads. It asks you to type `yes` one time, and then plans and applies each layer in turn. Terraform can't plan a layer until the layers it looks up exist, so the plans can't all run up front.

State is local for now, so run the script on the machine that has each layer's state files and `terraform.tfvars`. A fresh clone has no state, so Terraform plans to create everything again, and the apply fails on resources that already exist. See [ADR 0002](adr/0002-local-state-first.md).

The script stops at the first failure, and at any plan that would destroy or replace a resource, unless you add `-AllowDestroy`. A rerun is safe, because the layers that are already deployed show no changes. On a deployed environment, `-PlanOnly` works as a drift check.

After it applies `30-governance`, the script reminds you to run [remediation](#remediate-existing-resources) about 30 minutes later.

## Remediate existing resources

After a governance apply, run `./examples/demo/platform/30-governance/scripts/policy-remediation.ps1 -WhatIf`, and then the same command without `-WhatIf`. It creates Azure Policy remediation tasks for resources that existed before a policy reached them. See [Run remediation after apply](../examples/demo/platform/30-governance/README.md#run-remediation-after-apply).

## Tear down

> [!WARNING]
> This destroys every deployed layer, and you can't undo it. Run it with `-PlanOnly` first.

```powershell
./scripts/destroy-all.ps1 -PlanOnly
./scripts/destroy-all.ps1
```

The script finds every layer with state and destroys them in reverse dependency order: workloads, landing zones, `30-governance`, `20-connectivity`, and then `10-management`. It plans every layer first, shows a summary, and asks you to type `yes` one time. It stops at the first failure, and a rerun skips layers that are already empty.

Both scripts leave `examples/demo/bootstrap/` alone unless you add `-IncludeBootstrap`. Resources that policy remediation created aren't in any state file, so check for leftovers in the portal afterward.
