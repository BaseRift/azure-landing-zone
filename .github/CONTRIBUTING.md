# Contributing

Thanks for your interest in the BaseRift Landing Zone Accelerator. This repository doesn't accept outside contributions yet, so the maintainers close pull requests from other people without review. That keeps the design consistent while the project is young. This page will say so when that changes.

## What you can do

- **Report a bug.** Open an issue with the [bug report form](https://github.com/BaseRift/azure-landing-zone/issues/new?template=bug_report.yml). Include the layer or module, your Terraform and provider versions, and the error or plan output, with IDs and secrets removed.
- **Ask a question.** Open an issue with the [question form](https://github.com/BaseRift/azure-landing-zone/issues/new?template=question.yml).
- **Report a vulnerability.** Don't open a public issue. Follow the [security policy](SECURITY.md).
- **Use the code.** Fork it, clone it, and tailor it under the [MIT License](../LICENSE). [Use BaseRift for a deployment](../docs/use-baserift.md) describes how to keep a clone up to date with new releases.

## Before you open an issue

1. Check the [roadmap](../docs/roadmap.md) and the [known gaps](../docs/security-baseline.md#known-gaps). Your idea might already be on the list, or left out on purpose.
2. Search the existing issues.
3. Remove tenant IDs, subscription IDs, resource IDs, and anything secret from logs and plan output.

## Repository layout

| Folder | What's in it |
|---|---|
| `modules/` | The product: the modules that every deployment calls, such as wrappers over AVM. |
| `examples/demo/bootstrap/` | Pipeline identities and optional state storage, with plain `azurerm` resources and local state. |
| `examples/demo/platform/` | The platform layers: root modules with one state each (`10-`, `20-`, `30-`). |
| `examples/demo/landing-zones/` | One root module per landing zone, each a call to `modules/subscription-vending`. See [ADR 0012](../docs/adr/0012-spoke-module.md). |
| `examples/demo/workloads/` | The sample workload, a root module that deploys into a landing zone. |
| `docs/` | Reference pages, the deploy guide, the roadmap, and the [architecture decision records](../docs/adr/README.md). |
| `scripts/` | Scripts that deploy, tear down, and ship changes, and the one that draws the README diagram. |
| `.github/` | This page, the security policy, and issue and pull request templates. |

`bootstrap/` and each folder under `platform/`, `landing-zones/`, and `workloads/` in `examples/demo/` is a root module that you deploy, with its own state. You never deploy the folders in `modules/` directly. See [Platform layers](../examples/demo/platform/README.md).

## For maintainers

The rest of this page is for the maintainers.

### How changes are made

The rules in [`CLAUDE.md`](../CLAUDE.md) shape every change: exact version pins, a price check before each resource, and an ADR for each significant choice. Every change ships through a pull request, with its checks in `scripts/ship.ps1`.

### Tools

Besides Terraform and the Azure CLI, you need these tools. On Windows, install each one with `winget install <ID>`.

| Tool | Purpose | winget ID |
|---|---|---|
| TFLint | Finds Terraform mistakes that `validate` misses. | `TerraformLinters.tflint` |
| terraform-docs | Generates the inputs and outputs tables in each README. | `Terraform-docs.Terraform-docs` |
| Vale | Checks the writing style of docs and comments. | `errata-ai.Vale` |

Then download the linter plugins and styles, once per clone:

```bash
tflint --init
vale sync
```

### Checks

Run these commands from the repository root before each commit:

```bash
terraform fmt -recursive
tflint --recursive
vale --glob='!**/{.terraform,.alzlib}/**' .
terraform-docs -c .terraform-docs.yml <module-folder>
```

### Update the README diagram

The README shows `docs/images/architecture-light.svg` or `architecture-dark.svg`, to match the reader's theme. Don't edit them by hand. Change the layout in `scripts/make-architecture-svg.py`, and run it to update both:

```bash
python scripts/make-architecture-svg.py docs/images
```

### Ship a change

From a feature branch, run:

```powershell
./scripts/ship.ps1 -Message "feat(bootstrap): add identities"
```

The script shows what will ship, and runs `terraform fmt -check`, TFLint, and Vale on the changed files. It runs `terraform test` in each changed module that has tests, and `scripts/check-policy-docs.py` when the governance archetypes or [Policies](../docs/policies.md) change. It then asks you to type `yes`, and commits, pushes, opens a pull request, and squash-merges it. It finishes on an updated `main` with the feature branch deleted. Run `Get-Help ./scripts/ship.ps1 -Detailed` for all options.

In Claude Code, type `/ship-pr` instead. Claude writes the commit message and the pull request description, and then runs the same script without the prompt.

The script merges without waiting for a review, so review your changes before you run it.
