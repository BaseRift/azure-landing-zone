# 0024: Three manual deployment workflows

- **Status:** Accepted; settings files committed instead of repository variables by [0025](0025-commit-the-demo-settings.md); deploy all split into a plan job and an apply job for each layer by [0031](0031-deploy-all-jobs-per-layer.md); plan and apply workflows removed by [0033](0033-plan-only-mode-in-deploy-all.md)
- **Date:** 2026-12-14

## Context

One person runs Terraform from one machine today (ADR 0002). `examples/demo/bootstrap` already creates a `plan` identity, an `apply` identity, and the state storage account, but it gives the identities no Azure roles, and nothing uses them yet.

Four facts shape the pipeline:

- **Layers depend on each other at plan time.** Layers find each other by name with data sources (ADR 0006, ADR 0023). On an empty environment, a layer's plan fails until the layers it looks up exist. That's why `scripts/deploy-all.ps1` plans and applies each layer in turn.
- **A saved plan keeps what it read at plan time.** When an earlier layer changes something a later layer looks up, such as the hub firewall, the later layer's saved plan misses it.
- **GitHub Team can't pause a workflow for approval in a private repository.** GitHub's [deployments and environments](https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments) reference says: "If you are on a GitHub Free, GitHub Pro, or GitHub Team plan, required reviewers are only available for public repositories." Custom deployment protection rules and wait timers have the same limit. The [GitHub plans](https://docs.github.com/en/get-started/learning-about-github/githubs-plans) page lists deployment protection rules for private repositories only under Enterprise. Deployment branch rules do work on Team.
- **New repositories use immutable OIDC subjects.** GitHub's [OIDC reference](https://docs.github.com/en/actions/reference/security/oidc) says repositories created after July 15, 2026 use a subject with the owner and repository IDs, for example `repo:contoso@123456/azure-landing-zone@654321:ref:refs/heads/main`. Bootstrap builds `repo:<org>/<repo>:...`, which doesn't match, so every sign-in would fail.

With required reviewers, one workflow could plan each layer, pause for a person, and then apply. Team has no pause, so we split that workflow in two ways.

## Decision

**Three workflows. You start each one by hand, each runs only from `main`, and they share one concurrency group, so only one changes Azure at a time:**

1. **Deploy all** plans and applies each layer you tick, in turn, in deploy order (platform, landing zones, workloads), like `scripts/deploy-all.ps1`. Use it for a first deployment, and after a change that later layers look up. Nobody reviews its plans. It stops at the first failure, and at the first plan that destroys or replaces a resource, unless you tick `allow_destroy`.
2. **Plan** shows one checkbox per layer, all ticked by default. It plans each ticked layer, and saves the plans as an artifact. You read each plan in the run's log, and take the run ID from the run's URL.
3. **Apply** takes the plan run's ID, or, with the box left empty, uses the latest successful plan run. GitHub can't list runs in a dropdown. It checks that the run came from `main` and succeeded, checks out the commit it planned, and applies every saved plan, in deploy order. It can't apply a layer the run didn't plan. It checks every plan before it applies any, and refuses plans with destroys unless you tick `allow_destroy`.

Plan and apply are the reviewed path, for everyday changes. Reading the plan and starting the apply is the approval. HashiCorp's [Running Terraform in automation](https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform) describes this pattern: `terraform plan -out=tfplan`, then `terraform apply tfplan`, so what you reviewed is what runs.

**Bootstrap stays out of every workflow.** It creates the identities the workflows sign in with. A workflow that could change them could grant itself more rights. The Azure landing zones accelerator also runs its bootstrap by hand.

**Roles, granted by bootstrap at the Tenant Root Group:**

| Identity | Role | Used by |
|---|---|---|
| `plan` | Reader, and Storage Blob Data Contributor on the state account | The plan workflow, with no GitHub environment. Subject: `ref:refs/heads/main`. |
| `apply` | Owner, and Storage Blob Data Contributor on the state account | Deploy all and apply, in the `prod` environment, limited to `main`. Subject: `environment:prod`. |

These are the roles the [ALZ accelerator](https://azure.github.io/Azure-Landing-Zones/accelerator/faq/permissions/) uses. It scopes them to the intermediate root. We need the Tenant Root Group, because `30-governance` creates `alz` and moves subscriptions out of the root. It needs Owner because `30-governance` creates role assignments for policy identities. Bootstrap builds both subjects from the prefix GitHub reports for the repository.

**State moves to the storage account for every layer except bootstrap.** Each layer gets an empty `backend "azurerm" {}` block, and a git-ignored `backend.hcl` supplies the account, container, and key, as ADR 0002 planned. The workflows write `backend.hcl` from repository variables, and local runs use the same file, so you and the workflows share one state, with locking. No layer has resources yet, so there's no state to migrate.

**Variable files come from repository variables.** Deploy all and plan write `shared.tfvars` and each layer's `terraform.tfvars` from them. Apply needs no variable files, because the saved plan holds the values.

## Consequences

- **Deploy all changes Azure without a review.** Anyone who can start workflows on `main` can use it. The destroy check is its only guard. Keep write access to this repository small.
- **Local applies are for emergencies only.** You can still apply from your own machine against the same state, but that skips the workflows. Later, you can remove your own access to the state blobs to enforce this.
- **After a change that later layers look up, use deploy all, or plan and apply twice.** Removing a hub feature still needs the reverse order from ADR 0023.
- **A stale plan doesn't run.** If state changed after the plan, `terraform apply tfplan` refuses it. Plan again.
- **Plan artifacts hold state and variable values.** Keep the repository that runs the workflows private, and keep artifacts for seven days. Plan and apply use the same Terraform version and runner OS, because HashiCorp says "An error will be produced if Terraform or any plugins are upgraded between creating and applying a plan."
- **Owner at the Tenant Root Group is broad.** Only `main` can reach the `apply` identity, and `main` needs a pull request. A medium-sized company can split platform and landing zone identities later.
- **On GitHub Enterprise, one workflow replaces all three.** Required reviewers on `prod` pause each layer between its plan and its apply. Write a new ADR when you move.
- **Running bootstrap with roles needs tenant-wide rights.** The operator needs Owner at the Tenant Root Group, for example through [elevated access](https://learn.microsoft.com/azure/role-based-access-control/elevate-access-global-admin), for that one apply.
- **A clone without state storage** removes the `backend` blocks to keep local state.
- **Plans on pull requests come next.** Most Terraform pipelines show the plan in the pull request, so you review it with the code, before the merge. Here, you first see it after the merge. The fix is the plan job on a `pull_request` trigger, with no saved artifacts, and a second federated credential for `plan` with the subject `pull_request`.
- **Left for later:** automatic layer selection from changed files, a nightly drift check, and applying part of a plan run.

This decision amends ADR 0002: every layer except bootstrap now uses remote state.
