# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

The BaseRift Landing Zone Accelerator (`alz-platform`) is a right-sized Azure landing zone built with Terraform. It follows Cloud Adoption Framework (CAF) and Azure landing zone (ALZ) best practices, and its modules wrap Azure Verified Modules (AVM).

It's built for small businesses and designed to grow with them into medium-sized ones. Keep the defaults right for a small company, and make what a medium-sized company needs available behind feature flags.

It's a template that small and medium-sized companies can clone and tailor. Code quality, documentation, and clear design decisions matter as much as working infrastructure.

BaseRift is the family name for several accelerators (ADR 0020). Name this one in docs like this:

- At the first mention on a page, write the full name, BaseRift Landing Zone Accelerator. After that, write "the accelerator" or "BaseRift Landing Zone" instead.
- Keep "BaseRift" alone where it means the family or the company, for example, the license holder and the root management group's display name.
- Don't put "Azure" in the name. Describe it as an accelerator for Microsoft Azure.
- Don't rename identifiers, such as `baserift_version`, `baserift_ref`, or the repository name.

## How to work in this repository

Leave the reasoning behind every change, in the conversation and in the docs:

- Before a change, say what you'll do and why.
- After a change, explain the key concept in one or two short paragraphs.
- When there's a best-practice trade-off, name it and say which way you went.
- Base best-practice recommendations on official documentation. Link the source, and quote the rule when it's short. Check these sources:
  - Microsoft Learn: CAF, Azure landing zones, and the Azure Well-Architected Framework.
  - The AVM specs.
  - HashiCorp's Terraform docs and style guide.
  - Provider and module docs on registry.terraform.io.
- When no source covers a question, say so, and label your recommendation as your own opinion. Don't present a convention or a preference as an established best practice.

## Writing style

Use the [Microsoft Writing Style Guide](https://learn.microsoft.com/en-us/style-guide/welcome/) for everything you write in this repository: conversation replies, docs (`README.md`, ADRs, module docs), code comments, Terraform `description` strings, commit messages, and PR descriptions. Don't use ASD-STE100 Simplified Technical English here. This repository's rule takes precedence.

- Write in a warm, crisp, and direct voice. Address the reader as "you," and use the active voice and present tense.
- Use contractions and short sentences. Put the most important information first.
- Use sentence-style capitalization for headings and titles.
- Use current Microsoft product names exactly as they appear on Microsoft Learn, for example, "Microsoft Entra ID" (not "Azure AD").
- Use numbered lists for procedures and bulleted lists for options. Use the Oxford comma.
- Don't write "please," and don't use Latin abbreviations. Write "for example" instead of "e.g."
- Keep code comments short. Explain *why* the code exists, not what it does.
- Keep identifiers, commands, and conventional commit types (`feat:`, `fix:`) as they are.

Vale checks this style. See [Commands](#commands).

## Safety rules

> [!WARNING]
> Don't run `terraform apply`, `terraform destroy`, `terraform state rm`, `terraform state mv`, or `terraform import` until you've shown the user the plan or command and they've replied with an explicit "yes" in the current session. The same rule applies to any `az` command that changes Azure.

- You can run `terraform init`, `fmt`, `validate`, and `plan`, and read-only `az ... show` and `az ... list` commands, without asking.
- Before you show a plan that destroys or replaces resources, call it out clearly.
- Don't commit or push until you've shown the user the diff and they've approved it. The exception is `/ship-pr` (`.claude/skills/ship-pr/`, which runs `scripts/ship.ps1`): when the user types it, they approve the commit, push, pull request, and squash merge in one step.
- Never commit `*.tfvars`, `backend.hcl`, state files, or plan files. Run `git status` before each commit.
- Never print or store secrets, tokens, or keys in files or output.
- Check the cost of every resource before you add it, including resources that a module creates by default. Use the Azure pricing page or the [Azure retail prices API](https://learn.microsoft.com/rest/api/cost-management/retail-prices/azure-retail-prices), not memory.
- When a resource adds significant monthly cost, put it behind an `enable_<feature>` flag that defaults to `false`. Default to `true` only when the layer can't do its job without the resource, and say why in the variable's `description`. For example, Azure Firewall, Azure DDoS Protection, VPN and ExpressRoute gateways, Azure Bastion, and DNS Private Resolver are all behind flags.
- Set every cost flag explicitly when you call a module. Some AVM pattern modules turn expensive resources on by default.
- Tell the user when a change adds monthly cost, and list the cost in the layer's `README.md`.

## Current phase: Local execution only

- There's no deploy pipeline. `.github/workflows/ci.yml` runs offline checks on each pull request, with no Azure sign-in. The user runs Terraform from their local machine, signed in with `az login` (Azure CLI authentication).
- Don't create GitHub Actions workflows unless the user asks.
- Terraform state is local for every layer, with no `backend` block. See `docs/adr/0002-local-state-first.md`.
- Keep the two managed identities that `examples/demo/bootstrap/` creates, and its state storage account behind `create_state_storage = false`, even though nothing uses them. `docs/roadmap.md` lists the pipeline and the state migration that will.
- Work on feature branches with small commits and conventional commit messages (`feat:`, `fix:`, `docs:`, `chore:`).
- Don't add AI attribution to commits, pull requests, or docs: no `Co-authored-by` trailers for Claude, and no "Generated with Claude Code" lines.
- The repository is public, and it doesn't accept outside contributions yet. See `.github/CONTRIBUTING.md`.

## Commands

Run these commands in each Terraform layer:

```bash
cd examples/demo/platform/<layer>
terraform init
terraform fmt -recursive
terraform validate
terraform plan "-var-file=../../shared.tfvars" -out tfplan
terraform apply tfplan      # ONLY after the user says "yes"
```

Every layer reads the tenant and subscription IDs from the git-ignored `examples/demo/shared.tfvars`, and its own values from `terraform.tfvars`. Keep each value in one of the two files. In PowerShell, quote the `-var-file` argument. See `docs/adr/0023-hub-lookup-and-shared-settings.md`.

Run these commands from the repository root to lint and document Terraform:

```bash
tflint --init               # once per clone
tflint --recursive
terraform-docs -c .terraform-docs.yml <module-folder>   # updates the tables in its README.md
```

Run these commands from the repository root to check writing style:

```bash
vale sync                   # once per clone: downloads the Microsoft style to .vale/styles/
vale --glob='!**/{.terraform,.alzlib}/**' .   # lint all Markdown and Terraform files
vale path/to/file.md        # lint one file
```

Don't run plain `vale .`. Vale doesn't read `.gitignore`, so it also lints the modules and providers that Terraform downloads to `.terraform/` and `.alzlib/`.

`.vale.ini` sets up Vale. Add project terms that Vale flags as misspelled to `.vale/styles/config/vocabularies/Project/accept.txt`. The downloaded `Microsoft` package is git-ignored.

## Architecture

### Layers and state

Each directory in `examples/demo/platform/` is a root module that you deploy as a layer with its own state file. Deploy layers in numeric order:

1. `10-management`: Log Analytics workspace, and the data collection rule and Azure Monitor Agent identity for VM monitoring.
2. `20-connectivity`: Hub virtual network, private DNS zones, and an optional firewall.
3. `30-governance`: Management groups and policy. It needs the workspace from `10-management` and the private DNS zones from `20-connectivity`, because some policy role assignments are created on them. See `docs/adr/0004-governance-last.md`.

Every layer keeps local state. See `docs/adr/0002-local-state-first.md`.

Every layer contains `providers.tf`, `variables.tf`, `main.tf`, `outputs.tf`, `terraform.tfvars.example`, and a short `README.md`.

When a layer needs a value from an earlier layer, look it up with a data source by its deterministic name. Landing zones learn which hub features exist from `modules/hub-lookup`, so hub feature flags live only in `20-connectivity`. Use read-only `terraform_remote_state` only when a lookup isn't possible.

### Repository layout

```
modules/                        the product (ADR 0019); every module except
                                governance has offline tests in tests/
                                naming: shared CAF name parts, no AVM
                                hub-lookup: data-only, finds the hub's firewall,
                                gateway, and resolver (ADR 0023)
                                subscription-vending: spoke + hub integration on
                                avm-ptn-alz-sub-vending (ADR 0012)
                                management: the 10-management layer
                                connectivity: the 20-connectivity layer
                                governance: the 30-governance layer, with the
                                ALZ library in lib/
                                bootstrap: CI/CD identities + optional state
                                storage (plain azurerm, local state)
examples/demo/                  the reference deployment, one state per root
  bootstrap/                    calls modules/bootstrap, always local state
  platform/                     root modules, one state each (10-, 20-, 30-)
  landing-zones/                one root module per landing zone, each one call to
                                modules/subscription-vending (ADR 0008, ADR 0012)
  workloads/                    the sample workload, deployed into a landing zone
docs/                           reference pages, roadmap, release guide
  adr/                          Architecture Decision Records (NNNN-title.md)
scripts/                        deploy, destroy, ship, policy-doc checks, and
                                the README diagram generator
.github/                        CONTRIBUTING, SECURITY, CODEOWNERS, issue and
                                pull request templates, and the CI workflow
.claude/skills/ship-pr/         the /ship-pr skill
README.md, CHANGELOG.md,        root files that GitHub and readers look for first
LICENSE, VERSION
```

### Management group hierarchy

The hierarchy is simpler than full ALZ. Management group IDs use the `alz` prefix:

```
Tenant Root Group
└── alz                      intermediate root, main policy scope
    ├── alz-platform         parent for platform subscriptions, holds none itself
    │   ├── alz-management   management subscription: Log Analytics, bootstrap
    │   ├── alz-connectivity connectivity subscription: hub network, DNS
    │   ├── alz-identity     empty until a customer needs domain controllers
    │   └── alz-security     empty until a customer needs Microsoft Sentinel
    ├── alz-landingzones
    │   ├── alz-corp         private workloads, connected to the hub
    │   └── alz-online       internet-facing workloads
    ├── alz-sandbox
    └── alz-decommissioned
```

`30-governance` builds this hierarchy with `Azure/avm-ptn-alz` and a custom architecture definition in `modules/governance/lib/`. Don't hand-write policy initiatives that the ALZ library already provides.

Connectivity starts as hub-and-spoke in a single region.

## Technical rules

### Versions

- Use Terraform `>= 1.11` (some layers need 1.10 or 1.11), `azurerm ~> 4.0`, and `azapi ~> 2.0` where AVM needs it.
- Pin AVM modules to an exact version (`version = "0.15.0"`, not `~>`). AVM is pre-1.0, and minor versions can break.
- Before you add or upgrade a module, check its current version and inputs on registry.terraform.io. Don't guess input names.

### AVM usage

- Prefer AVM resource modules (`Azure/avm-res-*`) and pattern modules (`Azure/avm-ptn-*`).
- Create a wrapper in `modules/` only when it adds opinions: naming, tags, diagnostics, fixed subnet layouts, or secure defaults. Don't create pass-through wrappers that re-expose every AVM variable.
- `modules/bootstrap/` intentionally uses plain `azurerm` resources to keep dependencies minimal.
- Write every other hand-written resource and data source with `azapi`, and build IDs with its provider functions. Build each `parent_id` once, as a named local such as `management_resource_group_id`, so lookups read by name. Add `azurerm` to a layer only when an AVM module needs it. See `docs/adr/0015-azapi-primary-provider.md`.
- Set `enable_telemetry` explicitly from a variable that defaults to `false`, so no usage data goes to Microsoft without an opt-in.

### Conventions

- Build names with the CAF pattern `<type>-<workload>-<env>-<region>-<instance>`, for example, `rg-bootstrap-prod-plc-001` and `vnet-hub-prod-plc-001`. Use CAF abbreviations for the type, `prod`, `dev`, or `test` for the environment, and the region codes in `docs/adr/0001-naming-convention.md` (Poland Central is `plc`). Storage accounts and management groups are exceptions, also described in ADR 0001.
- Build names in `locals`, never inline.
- When code relies on a policy to finish a resource, such as a diagnostic setting or a private DNS record, add a comment that names the assignment. `docs/policies.md` lists what each one adds.
- Tag every resource with `managed_by = "terraform"`, `layer`, `owner`, and the user's tags.
- Give every variable a `description` and a `type`. Add a `validation` block when only some values are valid.
- Don't hardcode subscription IDs, tenant IDs, or resource IDs. Use variables or data sources instead.
- Use `for_each` with maps instead of `count` for anything that can have more than one instance.
- Use secure defaults:
  - No public IPs unless required.
  - Diagnostic settings that send to the central Log Analytics workspace.
  - TLS 1.2 or later.
  - Microsoft Entra ID authentication instead of shared keys wherever possible.

## Documentation

- Record each significant design decision as an ADR in `docs/adr/`, with context, decision, and consequences, in about one page.
- Keep the layer table in the root `README.md` up to date.
- When a change to `modules/` merges, list it under `[Unreleased]` in `CHANGELOG.md`. `docs/use-baserift.md` describes how to cut a release.
- Keep `docs/roadmap.md` up to date. Check off an item when you finish it, and add an item when the user defers work to later. Read it at the start of a task, to see what's planned.
- The documentation site lives in a separate repository, and builds from a clone of this one in a sibling folder. See `docs/adr/0021-site-in-its-own-repository.md`. When you add a landing zone, workload, or significant resource, tell the user that the site needs a diagram shape for it.
- In each module's `README.md`, describe its purpose, the AVM modules it wraps, a summary of inputs and outputs, and an example. You can use the terraform-docs format.
