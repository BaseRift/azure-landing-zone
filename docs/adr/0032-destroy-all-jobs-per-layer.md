# 0032: Destroy all runs every layer, with two jobs for each

- **Status:** Accepted; amends [0026](0026-destroy-all-workflow.md), [0027](0027-publish-the-deployment-workflows.md), and [0031](0031-deploy-all-jobs-per-layer.md)
- **Date:** 2026-12-17

## Context

ADR 0031 split deploy all into a plan job and an apply job for each layer. Destroy all (ADR 0026) still ran every layer in one job, so its run page hid each layer's progress, and its plans signed in as Owner.

It also had one checkbox for each layer. They let you destroy a layer that others still depend on, such as the hub without its landing zones.

## Decision

**Destroy all destroys every layer except bootstrap, one by one, in reverse deploy order.** For each layer, it runs a plan job and then a destroy job: `corp-example-vm`, `corp-example`, `30-governance`, `20-connectivity`, and `10-management`.

- **No checkboxes.** The workflow does what its name says. To destroy one layer, run `terraform destroy` in its folder.
- **You still type `destroy` to start it.** A first job checks the word, and that the run is on `main`, before any job signs in to Azure.
- **`destroy-layer.yml` holds the steps,** as a reusable workflow that runs only on `workflow_call`. Plan jobs sign in as `plan` (Reader), and destroy jobs as `apply` (Owner) in the `prod` environment.
- **A separate file from `deploy-layer.yml`.** One file with a `destroy` switch would repeat less, but then one wrong input could turn a deploy into a destroy.

**The trade-off: a late plan failure no longer stops the run while everything is in place.** ADR 0026 planned every destroy before it ran any. Now each layer plans right before its destroy, so if the plan for `20-connectivity` fails, the layers before it are already gone. In return, each plan reads the state of Azure after the earlier destroys, and the run page matches deploy all. `scripts/destroy-all.ps1` still plans everything first.

## Consequences

- **The run page shows each layer's progress,** and a failure stops every later layer.
- **You can't tick a subset by mistake.** You also can't tear down only the workload from the workflow.
- **After a failure, fix the cause and start a new run.** The layers that are already empty have nothing to destroy. **Re-run failed jobs** would use the old plan, and Terraform refuses it if the state changed.
- **Nobody reviews the destroy plans before they run,** as before. Run `scripts/destroy-all.ps1 -PlanOnly` first to see them.
- **On GitHub Enterprise, required reviewers on `prod` pause each layer** between its plan and its destroy.
- **`destroy-layer.yml` goes public with the other workflows.** The controls in ADR 0027 cover it, because only a manual workflow calls it.
