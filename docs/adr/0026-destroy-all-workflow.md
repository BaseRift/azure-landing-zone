# 0026: A destroy all workflow

- **Status:** Accepted; checkboxes removed, and each layer split into a plan job and a destroy job, by [0032](0032-destroy-all-jobs-per-layer.md)
- **Date:** 2026-12-15

## Context

ADR 0024 added three manual workflows that deploy: deploy all, plan, and apply. The only way to tear the demo down is still `scripts/destroy-all.ps1` on a local machine, signed in with the Azure CLI. That keeps a second path, with personal rights, that ADR 0024 wants to make rare.

A destroy can't be undone, and GitHub Team can't pause a workflow for an approval in a private repository (ADR 0024). So the workflow needs its own guard.

## Decision

**Add a fourth manual workflow, destroy all,** the workflow version of `scripts/destroy-all.ps1`:

- **One checkbox for each layer, all cleared by default.** A run destroys only the layers you tick, so a careless click destroys nothing. Bootstrap has no checkbox, as in the other workflows.
- **A `confirm` box that must say `destroy`.** It replaces the script's prompt to type `yes`, and the missing approval pause. This guard is a common pattern for destructive workflows, not an official rule.
- **Reverse deploy order:** workloads, landing zones, then `30-`, `20-`, and `10-`.
- **Plan every destroy before running any,** like the script. A layer whose plan fails stops the run while every layer is still in place.
- **The same sign-in and limits as deploy all:** the `apply` identity, the `prod` environment limited to `main`, and the shared `azure-prod` concurrency group.
- **Notices at the end** for what no state file covers: resources that policy remediation created, and the Log Analytics workspace's 14-day soft delete.

## Consequences

- **Anyone who can start workflows on `main` can destroy the demo.** The guard stops accidents, not a person with write access. Keep write access to this repository small, as ADR 0024 says.
- **Nobody reviews the destroy plans before they run.** They're in the run's log afterward. Run the script with `-PlanOnly` first when you want to see them.
- **Destroy all doesn't skip empty layers** the way the script does. An empty layer plans no changes, and its apply does nothing.
- **Adding a layer now means four workflow edits,** because each workflow hardcodes the list of layers.
