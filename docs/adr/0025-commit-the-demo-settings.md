# 0025: Commit the demo's settings in the private repository

- **Status:** Accepted
- **Date:** 2026-12-14

## Context

ADR 0024 has the deployment workflows write `backend.hcl`, `shared.tfvars`, and each layer's `terraform.tfvars` from GitHub repository variables, because `.gitignore` keeps every `*.tfvars` file out of git. Repository variables have no review and no history. Anyone with write access can change one without a pull request, and the `main` ruleset doesn't see it.

The sources point toward committing settings that hold no secrets:

- HashiCorp's [style guide](https://developer.hashicorp.com/terraform/language/style) lists only "Any `.tfvars` files that contain sensitive information" among the files not to commit. It also says: "We recommend that your repository's `main` branch be the source of truth for all environments."
- The Well-Architected Framework's [OE:05](https://learn.microsoft.com/azure/well-architected/operational-excellence/infrastructure-as-code-design) asks for "a strict policy of deploying infrastructure changes (including configuration changes) only through code."
- The repository that the [ALZ IaC accelerator](https://azure.github.io/Azure-Landing-Zones/accelerator/) generates contains a "Starter Terraform module with tfvars."
- GitHub's [Terraform `.gitignore` template](https://github.com/github/gitignore/blob/main/Terraform.gitignore) ignores all `*.tfvars`, because they're "likely to contain sensitive data." That's a safe default when a file might hold secrets.

The demo's settings hold IDs, feature flags, owners, and one contact email. They hold no secrets: the workflows sign in with OIDC, and state uses Microsoft Entra ID. They're private, though, and this repository syncs to a public one.

## Decision

- **Commit the demo's settings files** in this private repository: `examples/demo/backend.hcl`, `examples/demo/shared.tfvars`, and each layer's `terraform.tfvars`, bootstrap's included. A change to them goes through a pull request, like code.
- **Keep them out of the public repository.** The public sync excludes `*.tfvars` and `backend.hcl`, and its leak check refuses either path in the export.
- **Keep the public `.gitignore` unchanged,** so a clone of the template still ignores `*.tfvars`. Git keeps tracking a file after you add it once with `git add -f`, even when `.gitignore` matches it.
- **Never put a secret in a settings file.** A secret goes in Key Vault, or in a GitHub secret passed as `TF_VAR_<name>` to a variable with `sensitive = true`. The checks before each commit and the CI workflow scan for secrets with [gitleaks](https://github.com/gitleaks/gitleaks), and fail on a finding.
- **The workflows read the committed files.** Only the sign-in values stay GitHub repository variables: the tenant ID and the two client IDs.

This decision replaces the part of ADR 0024 that writes the settings files from repository variables.

## Consequences

- Every settings change is reviewed and has history, and a plan run uses exactly the settings in its commit.
- Anyone who can read this repository can read the tenant and subscription IDs and the contact email. Keep read access as small as write access.
- Values stay in git history. If a secret ever lands in a settings file, rotate it. Removing it from history isn't enough.
- Gitleaks catches keys and tokens in known formats, not a password you make up. The rule in the decision does most of the work.
- A new landing zone's `terraform.tfvars` needs `git add -f` the first time.
- When the deployment moves to its own repository (ADR 0022), the settings files move with it, and this repository commits none.
