# 0022: Keep an instance repository that references a release

- **Status:** Accepted
- **Date:** 2026-12-10

## Context

[ADR 0019](0019-versioned-modules-and-demo-example.md) describes two ways to use BaseRift: clone and tailor, or reference a release. [Use BaseRift for a deployment](../use-baserift.md) recommends the second for your own demo and lab tenants. An instance repository holds only roots and config, and calls `modules/` by a git source pinned to a tag.

Nothing tests that path today:

- The roots in `examples/demo/` call the modules by relative path, so they always run the working tree, not a release.
- The only proof that git sources work, including the governance library through `custom_url`, is a spike on 2026-12-04.
- The upgrade steps, the changelog, and the `library_ref` guard only matter when you move from one tag to the next. No deployment does that.

So a release can ship with a problem that only a git source shows. For example, a file that the module needs but that sits outside its folder, a broken tag, or a changelog that misses a breaking input change.

HashiCorp recommends that you pin git sources to a tag with `ref` ([Module sources: selecting a revision](https://developer.hashicorp.com/terraform/language/modules/sources#selecting-a-revision)). No Microsoft or HashiCorp source says how a module product should test its own releases. The rest of this decision is our own choice.

## Decision

- **Create a separate instance repository** that references BaseRift releases. It holds one root for each layer, the `corp-example` landing zone, and the `corp-example-vm` workload, like `examples/demo/`, and no modules.
- **Pin every module `source` and the library `custom_url` to the latest tag,** as [Reference a release](../use-baserift.md#reference-a-release) shows. The governance root passes `library_ref`, so the version guard runs.
- **Update it as part of each release.** After you tag a release, bump the refs in the instance repository, run `terraform init -upgrade` and `terraform plan` in each layer, and commit. A release isn't done until its instance plans cleanly.
- **Keep `examples/demo/` for development.** It still tests the current code before a tag exists. The instance repository changes only when a release does.
- **Mark it as a GitHub template repository,** so anyone who picks the "reference a release" path starts from working roots instead of from the snippets in the guide.

## Consequences

- The release process tests what a consumer actually runs: the tag, the git download, the library from `custom_url`, and the upgrade from the previous tag.
- There are two sets of roots. When a release changes a module's inputs, the roots in both `examples/demo/` and the instance repository change. The instance repository gets that change at release time, guided by the changelog, which also tests the changelog.
- The instance and the demo use the same management group IDs, such as `alz` and `alz-platform`, so you can't deploy both in one tenant at the same time. Use a second tenant, or deploy only one of them at a time.
- The instance names its root management group `BaseRift`, because an instance can't change the display name in the library yet. The roadmap has a spike to lift that limit.
- The repository is public, so `terraform init` needs no Git credentials. A pipeline that deploys the instance later still needs the Azure DevOps work that ADR 0019 describes, but not on GitHub Actions.
- [Use BaseRift for a deployment](../use-baserift.md) gets a release step that updates the instance repository, and links to it as the working example of "reference a release."
- When you add a landing zone, workload, or significant resource to the instance, the documentation site needs a matching change in its own repository, as [ADR 0021](0021-site-in-its-own-repository.md) describes.
