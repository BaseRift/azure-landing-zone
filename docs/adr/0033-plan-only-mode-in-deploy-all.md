# 0033: A plan only mode in deploy all replaces the plan and apply workflows

- **Status:** Accepted; amends [0024](0024-manual-deployment-workflows.md), [0027](0027-publish-the-deployment-workflows.md), and [0031](0031-deploy-all-jobs-per-layer.md)
- **Date:** 2026-12-17

## Context

ADR 0024 added two workflows for reviewed changes: plan saved the plans of the layers you ticked, and apply ran those saved plans. Deploy all did both steps with no review.

Deploy all now has a plan job and an apply job for each layer (ADR 0031), so it does the same planning. Keeping plan and apply meant two more copies of the layer list, and a third way to deploy.

## Decision

**Remove `plan.yml` and `apply.yml`, and add a `plan_only` checkbox to deploy all.** It's cleared by default.

- **Cleared, deploy all works as before.** It plans and applies each ticked layer in turn.
- **Ticked, every ticked layer runs its plan job, and no apply job runs.** Only the `plan` identity (Reader) signs in to Azure, and the run saves no plan artifacts.
- **A plan that destroys or replaces a resource gives a warning in plan only mode,** instead of stopping the run, so you see the plans of the later layers too.

To review a change, run deploy all with `plan_only`, read the plans in the log, and then run it again without `plan_only`.

## Consequences

- **The run that applies makes new plans.** Apply used to run the exact plans you had read, which is the pattern in HashiCorp's [Running Terraform in automation](https://developer.hashicorp.com/terraform/tutorials/automation/automate-terraform). Now, a change to the code or to Azure between the two runs also gets applied. Run the second one soon after the first. The destroy check still stops a plan that destroys or replaces a resource.
- **Plan only needs a deployed environment.** On an empty one, the first layer plans, and then a later layer fails, because its lookups find nothing yet (ADR 0024).
- **Plan only misses knock-on changes.** When a change to the hub affects a landing zone, the landing zone's plan shows it only after the hub is applied.
- **Plan only works as a drift check** on a deployed environment, like `scripts/deploy-all.ps1 -PlanOnly`.
- **Adding a layer means two workflow edits,** in `deploy-all.yml` and `destroy-all.yml`, instead of four.
- **The identities and their roles don't change.** The `plan` identity still makes every plan.
- **On GitHub Enterprise, required reviewers on `prod` bring back a true review:** each layer pauses between its plan and the apply of that same plan.
