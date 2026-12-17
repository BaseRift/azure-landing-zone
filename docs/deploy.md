# Deploy the demo

This guide deploys the BaseRift Landing Zone Accelerator's demo, `examples/demo/`, from your own machine or [with GitHub Actions](#deploy-with-github-actions). To run one layer at a time instead, see [Terraform commands](terraform-commands.md). To use the accelerator for your own company, see [Use BaseRift for a deployment](use-baserift.md).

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
3. Copy `examples/demo/shared.tfvars.example` to `shared.tfvars`, and fill in the tenant and subscription IDs. Every layer reads it.
4. In each layer that you want, copy `terraform.tfvars.example` to `terraform.tfvars`, and fill in the layer's own values. Don't repeat a value from `shared.tfvars`: the scripts stop if you do, because Terraform would use the shared one without a warning.
5. [Deploy the layers](#deploy-every-layer) in order.

## Deploy every layer

```powershell
./scripts/deploy-all.ps1
```

The script gives every layer `examples/demo/shared.tfvars`. It deploys the platform layers, and each landing zone and workload that has a `terraform.tfvars` file, in dependency order: `10-management`, `20-connectivity`, `30-governance`, landing zones, and then workloads. It asks you to type `yes` one time, and then plans and applies each layer in turn. Terraform can't plan a layer until the layers it looks up exist, so the plans can't all run up front.

Every layer except bootstrap keeps its state in the storage account that bootstrap creates, so you can run the script from any machine that has the settings files. See [ADR 0024](adr/0024-manual-deployment-workflows.md).

The script stops at the first failure, and at any plan that would destroy or replace a resource, unless you add `-AllowDestroy`. A rerun is safe, because the layers that are already deployed show no changes. On a deployed environment, `-PlanOnly` works as a drift check.

After it applies `30-governance`, the script reminds you to run [remediation](#remediate-existing-resources) about 30 minutes later.

## Deploy with GitHub Actions

`.github/workflows/` has two manual workflows that deploy and destroy the demo from GitHub Actions, with no secrets. They sign in to Azure as the two identities that bootstrap creates, through OpenID Connect (OIDC). See [ADR 0024](adr/0024-manual-deployment-workflows.md).

| Workflow | What it does | Signs in as |
|---|---|---|
| Deploy all | Plans and applies each layer you tick, in turn, with two jobs for each layer ([ADR 0031](adr/0031-deploy-all-jobs-per-layer.md)) | `plan` (Reader) for plans, and `apply` (Owner) for applies |
| Destroy all | Destroys every layer except bootstrap, in reverse order, with two jobs for each layer, after you type `destroy` ([ADR 0032](adr/0032-destroy-all-jobs-per-layer.md)) | `plan` (Reader) for plans, and `apply` (Owner) for destroys |

To see what Deploy all would change, tick `plan_only`. It plans each layer you tick, and applies nothing. Read the plans in the log, and then run it again without `plan_only`. The second run makes new plans, so run it soon after the first. Plan only needs an environment that's already deployed, because a layer's plan fails until the layers it looks up exist. See [ADR 0033](adr/0033-plan-only-mode-in-deploy-all.md).

Deploy all calls `deploy-layer.yml` once for each layer, and Destroy all calls `destroy-layer.yml`, so copy those files too. If an apply or a destroy fails, start a new run instead of rerunning the failed job. The failed job would use its old plan, and Terraform refuses a plan when the state has changed since.

They don't run in this repository: they're examples for your own private copy. To use them there:

1. Set `github_subject_prefix` in bootstrap to your repository's prefix, and deploy bootstrap. Its `github_oidc_subjects` output lists the subjects that the identities trust.
2. Create the repository variables `AZURE_TENANT_ID`, `AZURE_CLIENT_ID_PLAN`, and `AZURE_CLIENT_ID_APPLY`, from bootstrap's outputs.
3. Create an environment named `prod`, and limit its deployment branches to `main`.
4. Commit `examples/demo/shared.tfvars`, `backend.hcl`, and each layer's `terraform.tfvars` in your private copy. The workflows read them. `.gitignore` ignores `*.tfvars`, so remove that line, or add the files with `git add -f`. Keep secrets out of them.

Only people with write access can start the workflows, and the identities trust only your repository, so a fork can't reach your tenant. See [ADR 0027](adr/0027-publish-the-deployment-workflows.md).

## Turn a hub feature on or off

Switch hub features, such as `enable_firewall`, `enable_vpn_gateway`, `enable_vpn_point_to_site`, and `enable_private_dns_resolver`, only in `20-connectivity`. Landing zones look up what the hub has and follow it. Each landing zone's `hub_features` output shows what it found. See [ADR 0023](adr/0023-hub-lookup-and-shared-settings.md).

To turn a feature on, change the flag and run `./scripts/deploy-all.ps1`. It applies the hub first, and then the landing zones pick up the feature.

To turn the VPN or ExpressRoute gateway off, go in two steps, because Azure can refuse to delete a gateway while spoke peerings use it:

1. In each landing zone's `terraform.tfvars`, set `use_hub_gateway = false`, and apply the landing zones.
2. In `20-connectivity`, set the gateway flag to `false`, and apply it.

After that, you can remove `use_hub_gateway = false` again. With no gateway in the hub, the landing zones don't use one.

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
