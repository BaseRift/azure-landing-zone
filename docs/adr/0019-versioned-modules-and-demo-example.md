# 0019: Ship BaseRift as modules, with a demo deployment in examples

- **Status:** Accepted
- **Date:** 2026-12-04

## Context

Each platform layer is a root module that you deploy from this repository. That works for one deployment. BaseRift is meant to run many: one for each customer, and some for your own demos. If each deployment adds folders to `platform/` or `landing-zones/`, the template turns into one company's deployment, and a fix in one copy never reaches the others.

There are two ways to consume a template like this:

- **Clone and tailor.** A customer gets a full copy in their own repositories, for example in Azure DevOps, and changes what they need. They own the code and depend on nothing at run time.
- **Reference a release.** An instance repository calls the modules by a git source pinned to a tag, and upgrades by bumping the tag.

HashiCorp's rules for reusable modules apply to both. A module "intended to be called by one or more other modules must not contain any provider blocks" ([Providers within modules](https://developer.hashicorp.com/terraform/language/modules/develop/providers)). Reusable modules "should constrain only their minimum allowed versions" of providers ([Version constraints](https://developer.hashicorp.com/terraform/language/expressions/version-constraints#best-practices)). Examples belong in an `examples/` folder at the repository root ([Standard module structure](https://developer.hashicorp.com/terraform/language/modules/develop/structure)).

## Decision

- **The product is `modules/`.** Each platform layer becomes a module: `bootstrap`, `management`, `connectivity`, and `governance`, next to `naming` and `subscription-vending`. Modules have no provider blocks and set only minimum provider versions. AVM modules inside them stay pinned to exact versions.
- **The reference deployment is `examples/demo/`.** It holds one thin root for each layer, the `corp-example` landing zone, and the `corp-example-vm` sample workload. Each root keeps its own state, so ADR 0006 and ADR 0008 still hold. The roots call the modules by relative path, so the demo always tests the current code.
- **Tailor in roots and config, not in modules.** A customer clone changes `*.tfvars`, its roots, and its own library additions. A change that other customers need goes into `modules/` upstream behind a flag, and ships in a release. That keeps upgrades of a clone to a merge with few conflicts.
- **Releases are git tags with semantic versions,** starting at `v0.1.0`. The inputs will still change before `v1.0.0`.
- **The governance module carries the policy library in `modules/governance/lib/`.** The root points the `alz` provider at it. A clone uses a relative path. An instance repository uses a git URL with the same `?ref=` as the module source. The provider passes `custom_url` to go-getter, and a spike on 2026-12-04 loaded `alz-lite` from this private repository that way, using local Git credentials.

## Consequences

- The roots in `examples/demo/` declare variables again to pass them to their modules. A root declares only what its `terraform.tfvars.example` sets, and module defaults cover the rest. This duplication is the usual price of thin roots.
- An instance repository that references a release names the version twice: in each module `source`, and in the library `custom_url`. A module `source` must be a literal, so the two can't share one value. The governance module reads its release from the `VERSION` file at the repository root. When the root passes the library ref as `library_ref`, a `precondition` fails the plan if the two differ.
- A pipeline that references a release needs Git read access to this repository. On Azure DevOps, the job token reaches another repository only when the repository is named in a `checkout` step or a `uses` statement ([Job access tokens](https://learn.microsoft.com/azure/devops/pipelines/process/access-tokens)). No Microsoft or HashiCorp page shows how to give that token to the `git clone` that Terraform starts, so the pipeline needs its own spike. A customer clone doesn't have this problem, because its paths are local.
- The `bootstrap` identities trust GitHub Actions only. An Azure DevOps customer needs federated credentials for a service connection.
- Scripts, the documentation site, and the docs point at the new paths. ADRs keep the paths they had when they were written.

**Update, 2026-12-10:** The repository is now public, so an instance repository references a release without Git credentials. The pipeline point above still applies to a private fork or mirror. See [ADR 0022](0022-instance-repository-that-references-a-release.md).
