# 0027: Publish the deployment workflows as examples

- **Status:** Accepted; `deploy-layer.yml` added by [0031](0031-deploy-all-jobs-per-layer.md), and `destroy-layer.yml` by [0032](0032-destroy-all-jobs-per-layer.md); `plan.yml` and `apply.yml` removed by [0033](0033-plan-only-mode-in-deploy-all.md)
- **Date:** 2026-12-15

## Context

ADR 0024 added three manual workflows that deploy the demo: deploy all, plan, and apply. ADR 0026 added a fourth, destroy all. Until now, only the pull request checks in `ci.yml` went public. The deployment workflows stayed private, so the public docs couldn't describe them, and a company that clones the accelerator had to write its own pipeline.

The workflows have run against a test tenant, and every layer deploys through them. A public workflow file raises one question: can someone outside the organization run it, and reach Azure?

## Decision

**Publish the four deployment workflows** (`plan.yml`, `apply.yml`, `deploy-all.yml`, and `destroy-all.yml`) as examples to copy. They don't run in the public repository.

Four controls stop a run by someone outside the organization from reaching Azure:

- **Manual triggers only.** Each workflow runs only on `workflow_dispatch`. GitHub lets only people with write access start a workflow by hand ([Manually running a workflow](https://docs.github.com/actions/managing-workflow-runs-and-deployments/managing-workflow-runs/manually-running-a-workflow)). A pull request, an issue, or a fork can't start one.
- **Sign-in tied to one repository.** Each federated credential trusts a subject with the owner ID and the repository ID, such as `repo:contoso@123456/azure-landing-zone@654321:environment:prod` (ADR 0024). A copy of a workflow in a fork, or in the public repository, gets a token with other IDs, and Microsoft Entra ID refuses it.
- **No settings in the public repository.** The client IDs are repository variables, and the `prod` environment is a repository setting. Neither one goes public, and forks don't get them.
- **The workflows read settings that stay private.** They need `examples/demo/shared.tfvars` and `backend.hcl`, which a deployment commits in its own private repository (ADR 0025).

In the public repository, turn the four workflows off, and set **Workflow permissions** to read-only. This adds defense in depth, and it stops runs that could only fail. Never add `pull_request_target` or `workflow_run` triggers to these workflows: those run code from a fork with the repository's permissions.

## Consequences

- **Customers get a tested pipeline.** A deployment copies the workflows, creates the repository variables from bootstrap's outputs, creates the `prod` environment, and commits its settings files.
- **The public docs can describe the workflows.** `docs/deploy.md` gets a section for them.
- **The workflows must not name private files,** like every public file. The sync's leak checks cover them.
- **The public repository has workflows that never run there.** They show as turned off on its Actions tab.
- **A change to a workflow is a public change,** and it goes out with the next sync.
