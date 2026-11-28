# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

BaseRift (`alz-platform`) is a right-sized Azure landing zone built with Terraform. It follows Cloud Adoption Framework (CAF) and Azure landing zone (ALZ) best practices, and its modules wrap Azure Verified Modules (AVM).

It's built for small businesses and designed to grow with them into medium-sized ones. Keep the defaults right for a small company, and make what a medium-sized company needs available behind feature flags.

It's a template that small and medium-sized companies can clone and tailor. Code quality, documentation, and clear design decisions matter as much as working infrastructure.

## How to work with the user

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

- There's no CI/CD pipeline yet. The user runs Terraform from their local machine, signed in with `az login` (Azure CLI authentication).
- Don't create GitHub Actions workflows unless the user asks.
- Terraform state is local for every layer. There's no `backend` block yet. See `docs/adr/0002-local-state-first.md`.
- `bootstrap/` creates two managed identities for a future GitHub OIDC pipeline. Keep these identities, even though nothing uses them yet. Its state storage account stays behind `create_state_storage = false` until the state migration.
- Work on feature branches with small commits and conventional commit messages (`feat:`, `fix:`, `docs:`, `chore:`).

## Commands

Run these commands in each Terraform layer:

```bash
cd platform/<layer>
terraform init              # add -backend-config=../../backend.hcl after the state migration
terraform fmt -recursive
terraform validate
terraform plan -out tfplan
terraform apply tfplan      # ONLY after the user says "yes"
```

Run these commands from the repository root to lint and document Terraform:

```bash
tflint --init               # once per clone
tflint --recursive
terraform-docs -c .terraform-docs.yml <module-folder>   # updates the tables in its README.md
```

`backend.hcl` is git-ignored. Create it after the state migration.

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

Each directory in `platform/` is a root module that you deploy as a layer with its own state file. Deploy layers in numeric order:

1. `10-management`: Log Analytics workspace. Data collection rules come later, with VM monitoring.
2. `20-connectivity`: Hub virtual network, private DNS zones, and an optional firewall.
3. `30-governance`: Management groups and policy. It needs the workspace from `10-management` and the private DNS zones from `20-connectivity`, because some policy role assignments are created on them. See `docs/adr/0004-governance-last.md`.

For now, every layer keeps local state. After the migration, all layers share `backend.hcl`, and each layer sets only its own state key in `providers.tf`: `backend "azurerm" { key = "<layer>.tfstate" }`. `bootstrap/` always keeps local state.

Every layer contains `providers.tf`, `variables.tf`, `main.tf`, `outputs.tf`, `terraform.tfvars.example`, and a short `README.md`.

When a layer needs a value from an earlier layer, look it up with a data source by its deterministic name. Use read-only `terraform_remote_state` only when a lookup isn't possible.

### Repository layout

```
bootstrap/          CI/CD identities + optional state storage (plain azurerm, local state)
modules/            naming: shared CAF name parts, no AVM
                    planned wrappers over AVM: hub-network,
                    subscription-vending
platform/           root modules, one state each (10-, 20-, 30-)
landing-zones/      one root module per landing zone on avm-ptn-alz-sub-vending,
                    until subscription vending replaces them (ADR 0008)
workloads/          workload root modules that deploy into a landing zone
docs/adr/           Architecture Decision Records (NNNN-title.md)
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

`30-governance` builds this hierarchy with `Azure/avm-ptn-alz` and a custom architecture definition in `platform/30-governance/lib/`. Don't hand-write policy initiatives that the ALZ library already provides.

Connectivity starts as hub-and-spoke in a single region.

## Technical rules

### Versions

- Use Terraform `>= 1.9`, `azurerm ~> 4.0`, and `azapi ~> 2.0` where AVM needs it.
- Pin AVM modules to an exact version (`version = "0.15.0"`, not `~>`). AVM is pre-1.0, and minor versions can break.
- Before you add or upgrade a module, check its current version and inputs on registry.terraform.io. Don't guess input names.

### AVM usage

- Prefer AVM resource modules (`Azure/avm-res-*`) and pattern modules (`Azure/avm-ptn-*`).
- Create a wrapper in `modules/` only when it adds opinions: naming, tags, diagnostics, fixed subnet layouts, or secure defaults. Don't create pass-through wrappers that re-expose every AVM variable.
- `bootstrap/` intentionally uses plain `azurerm` resources to keep dependencies minimal.
- Set `enable_telemetry` explicitly from a variable that defaults to `false`, so no usage data goes to Microsoft without an opt-in.

### Conventions

- Build names with the CAF pattern `<type>-<workload>-<env>-<region>-<instance>`, for example, `rg-bootstrap-prod-plc-001` and `vnet-hub-prod-plc-001`. Use CAF abbreviations for the type, `prod`, `dev`, or `test` for the environment, and the region codes in `docs/adr/0001-naming-convention.md` (Poland Central is `plc`). Storage accounts and management groups are exceptions, also described in ADR 0001.
- Build names in `locals`, never inline.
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
- Keep `docs/blog-ideas.md` up to date while you work. Add an idea when a change produces a new ADR, a surprising default, a cost comparison with real prices, or a mistake worth sharing. Give it a working title, the angle, the source in this repository, and the status `Idea`. Tell the user when you add one.
- In each module's `README.md`, describe its purpose, the AVM modules it wraps, a summary of inputs and outputs, and an example. You can use the terraform-docs format.

## Roadmap

Check off each item when you finish it.

- [x] Bootstrap: CI/CD identities, and state storage behind `create_state_storage`. The `local_operator_object_ids` variable gives local operators `Storage Blob Data Contributor` on the state account.
- [ ] Migrate state: Turn on `create_state_storage`, add `backend.hcl`, and migrate each layer's state.
- [x] 10-management: Log Analytics workspace. Data collection rules come later, with VM monitoring.
- [x] 20-connectivity: Hub virtual network, private DNS zones, and an optional firewall. Diagnostic settings come from policy (ADR 0007).
- [x] 30-governance: Management group hierarchy and ALZ policies through `avm-ptn-alz`, with a custom `lib/`. `Deploy-Private-DNS-Zones` points at the hub's zones.
- [ ] Deploy the platform: `10-management`, `20-connectivity`, then `30-governance`, and run remediation.
- [ ] Role model: assign Azure roles to Microsoft Entra groups at management group scope, not to individual users. For example, platform owners on `alz-platform`, network operators on `alz-connectivity`, and readers on `alz`. Decide whether Terraform creates the groups or only references them, and cover break-glass accounts and Privileged Identity Management. Record the design in an ADR.
- [x] First example landing zone (corp) on `avm-ptn-alz-sub-vending`, with an example Windows VM workload. `30-governance` places landing zone subscriptions (ADR 0008).
- [ ] `modules/subscription-vending`.
- [ ] Multi-region: a second hub in another region, peered to the first, sharing the private DNS zones. The hub module already supports several hubs through `hub_virtual_networks`, but `20-connectivity` creates one `primary` hub today. Decide the address plan and region codes per region, and record the design in an ADR.
- [ ] Later: GitHub Actions pipeline (plan on PR, apply with approval, OIDC).
  - Open question: the repository is private on GitHub Pro. Pro supports environments in private repositories, but GitHub's docs don't confirm required reviewers there. Create the `prod` environment and check for the **Required reviewers** option. If it's missing, limit `prod` to the `main` branch, or start apply jobs only with `workflow_dispatch`.
