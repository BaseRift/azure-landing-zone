# 0031: A plan job and an apply job for each layer in deploy all

- **Status:** Accepted; amends [0024](0024-manual-deployment-workflows.md) and [0027](0027-publish-the-deployment-workflows.md). Destroy all gets the same split in [0032](0032-destroy-all-jobs-per-layer.md), and [0033](0033-plan-only-mode-in-deploy-all.md) adds a plan only mode
- **Date:** 2026-12-17

## Context

Deploy all (ADR 0024) ran every layer in one job, in a PowerShell loop over a hardcoded list. That has three costs:

- **The run page shows one job.** To find the layer that's running or failed, you search one long log.
- **Plans run as Owner.** One job has one Azure sign-in, so the `apply` identity also made the plans. Plan jobs only need `Reader`.
- **There's no place for an approval.** GitHub's required reviewers pause a job before it starts. They can't pause a loop between a plan and its apply.

Each layer still has to plan after you apply the layer before it, because its data sources look up what that layer created (ADR 0024).

## Decision

**Deploy all runs two jobs for each layer, in deploy order:** plan `10-management`, apply `10-management`, plan `20-connectivity`, apply `20-connectivity`, through to the workload.

- **`deploy-all.yml` lists the layers.** Each layer is one explicit job, chained to the layer before it with `needs`.
- **`deploy-layer.yml` holds the steps.** It's a [reusable workflow](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows) with a `plan` job and an `apply` job, and every layer calls it. It runs only on `workflow_call`, so nobody can start it alone.
- **Plan jobs sign in as `plan`, and apply jobs as `apply`.** Only apply jobs use the `prod` environment.
- **The destroy check is in the plan job.** A plan that destroys or replaces a resource fails there, unless you tick `allow_destroy`, so its apply job never starts.
- **The plan goes to the apply job as an artifact,** one for each layer, which expires after one day.

We considered writing all ten jobs out in `deploy-all.yml`. Everything would be in one file, but the same steps would repeat five times, and each Terraform or action upgrade would touch all ten jobs.

Plan, Apply, and Destroy all keep their loops. They have no apply step between two plans, so they don't need the split.

## Consequences

- **The run page shows each layer's progress,** and each job has its own log.
- **A layer you don't tick doesn't break the chain.** GitHub skips a job when a job it needs was skipped, so each layer's `if` checks `!cancelled() && !failure()`. [`failure()`](https://docs.github.com/en/actions/reference/workflows-and-actions/expressions) "returns `true` if any ancestor job fails," so a failure still stops every later layer.
- **A run with no layer ticked does nothing.** It used to fail with a message. Now it shows every layer as skipped.
- **Runs take a little longer.** Each layer uses two runners, and each one checks out the code and runs `terraform init`.
- **Start a new run after a failed apply.** **Re-run failed jobs** runs only the apply job again, with the old plan, and Terraform refuses that plan if the state changed. A new run makes a new plan, and the finished layers show no changes.
- **Plan artifacts hold state and variable values,** so keep the repository that runs the workflow private, as ADR 0024 says.
- **Nobody reviews the plans yet.** GitHub Team has no approval pause in private repositories. On GitHub Enterprise, add required reviewers to `prod`, and each layer waits between its plan and its apply, with no workflow change. That also adds an approval to Apply and Destroy all.
- **`deploy-layer.yml` goes public with the other workflows.** The controls in ADR 0027 cover it, because only a manual workflow calls it.
