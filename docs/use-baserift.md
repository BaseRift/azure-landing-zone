# Use BaseRift for a deployment

You can use the BaseRift Landing Zone Accelerator in two ways. Pick one for each deployment:

- **Clone and tailor.** The customer gets a full copy of this repository in their own Git service, such as GitHub or Azure Repos, and owns the code from then on. Use it for customer deployments.
- **Reference a release.** An instance repository holds only roots and config, and calls the modules here by a git source pinned to a tag. Use it for your own demo or lab tenants.

Both follow [ADR 0019](adr/0019-versioned-modules-and-demo-example.md): tailor roots and config, and leave `modules/` as it is. Releases are tags such as `v0.1.0`, listed in the [changelog](../CHANGELOG.md).

## Clone and tailor

1. Create an empty repository for the customer, and push a release to it:

   ```bash
   git clone --branch v0.1.1 https://github.com/BaseRift/azure-landing-zone.git contoso-landing-zone
   cd contoso-landing-zone
   git switch -c main
   git remote rename origin baserift
   git remote add origin <customer-repository-url>
   git push -u origin main
   ```

2. Set the customer's values. Copy `examples/demo/shared.tfvars.example` to `shared.tfvars` for the tenant and subscription IDs, and `terraform.tfvars.example` to `terraform.tfvars` in each root under `examples/demo/`. Both files are git-ignored, so keep the values somewhere safe too.
3. Set the root management group's display name. It's the one setting inside a module: the `display_name` of `alz` in `modules/governance/lib/alz-lite.alz_architecture_definition.yaml`. Change only that line. See [Per-customer settings](../modules/governance/README.md#per-customer-settings).
4. Change the roots as the customer needs. For example, remove the sample workload, or add a landing zone with a new folder under `examples/demo/landing-zones/`.
5. Deploy the layers in order, as [Deploy the demo](deploy.md) describes.

You can rename `examples/demo/` to the customer's name, for example `deployments/contoso/`. If you do, fix the relative module sources and the library path in `30-governance/providers.tf`.

### Upgrade a clone

1. Read the changelog entries between the customer's release and the new one.
2. Fetch the new release, and merge it:

   ```bash
   git fetch baserift --tags
   git switch -c upgrade/v0.2.0
   git merge v0.2.0
   ```

3. Resolve any conflicts. They come from files that both sides changed, usually the roots or the display name line.
4. Run `terraform plan` in each layer, and read every change before you apply it.

## Reference a release

An instance repository holds one root for each layer, like the roots in `examples/demo/`, and no modules. Each module `source` names the release:

```hcl
module "management" {
  source = "git::https://github.com/BaseRift/azure-landing-zone.git//modules/management?ref=v0.1.1"

  # ...
}
```

Terraform downloads the whole repository, and uses the folder after `//`. The repository is public, so it needs no Git credentials. If you reference a private fork or mirror instead, Terraform needs Git read access to it, and locally your Git credentials cover that.

The governance root names the release in three places. A module `source` must be a literal, so the three can't share one value:

```hcl
locals {
  # Same tag as the module source below.
  baserift_ref = "v0.1.1"
}

provider "alz" {
  library_references = [
    { path = "platform/alz", ref = "2026.11.0" },
    { custom_url = "git::https://github.com/BaseRift/azure-landing-zone.git//modules/governance/lib?ref=${local.baserift_ref}" },
  ]
}

module "governance" {
  source = "git::https://github.com/BaseRift/azure-landing-zone.git//modules/governance?ref=v0.1.1"

  library_ref = local.baserift_ref
  # ...
}
```

The module compares `library_ref` with its own release, from the `VERSION` file. If you bump one tag and not the other, `terraform plan` fails before it changes anything.

An instance repository can't change the display name in the library, so its root management group is called `BaseRift`. The roadmap has a spike to lift that limit.

### Upgrade an instance repository

1. Read the changelog entries between the two releases.
2. Change `?ref=` in every module `source`, and `baserift_ref` in the governance root.
3. Run `terraform init -upgrade` and `terraform plan` in each layer, and read every change before you apply it.

### Pipelines

A pipeline that references a release from this public repository needs no Git credentials. A private fork or mirror is different. On Azure DevOps, that case isn't solved yet: the job token reaches only the repositories that a pipeline names in a `checkout` step or a `uses` statement, and no documented recipe passes it to the `git clone` that Terraform starts. See [ADR 0019](adr/0019-versioned-modules-and-demo-example.md). A clone doesn't have this problem, because its module paths are local.

The bootstrap identities trust GitHub Actions only. An Azure Pipelines deployment needs federated credentials for a service connection.

## Release a new version

1. Merge the changes, and list each one under `[Unreleased]` in `CHANGELOG.md`.
2. On a release branch, rename `[Unreleased]` to the new version and date, add a new empty `[Unreleased]`, and set `VERSION` to the same number.
3. Merge the branch, then tag the merge commit on `main`, and push the tag:

   ```bash
   git tag -a v0.2.0 -m "BaseRift Landing Zone Accelerator v0.2.0"
   git push origin v0.2.0
   ```
