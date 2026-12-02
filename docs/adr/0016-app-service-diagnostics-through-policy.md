# 0016: Diagnostics for App Service through two built-in policies

- **Status:** Accepted
- **Date:** 2026-12-02

## Context

[ADR 0007](0007-diagnostics-through-policy.md) lets `Deploy-Diag-LogsCat` create every diagnostic setting. That assignment uses the built-in initiative `0884adba-2312-4468-abeb-5422caed1038`. Its 139 member policies don't include one for `microsoft.web/sites`, the type of both App Service apps and Function Apps. So a web app gets no setting and sends no logs. It doesn't show as noncompliant either, because no assigned policy covers it. The test web app in `workloads/corp-example-vm` found the gap.

The ALZ library used to cover these types. It still contains `Deploy-Diagnostics-Website`, `Deploy-Diagnostics-Function`, and `Deploy-Diagnostics-WebServerFarm`, all marked deprecated. Each says, "This policy is superseded by built-in initiative" `0884adba`. So the move to the built-in initiative dropped App Service coverage. No Microsoft source that this project found explains why.

Azure has two built-in policies outside the initiative:

| Policy | ID | Matches |
|---|---|---|
| Enable logging by category group for App Service (microsoft.web/sites) to Log Analytics | `c0d8e23a-47be-4032-961f-8b0ff3957061` | `kind` doesn't contain `functionapp` |
| Enable logging by category group for Function App (microsoft.web/sites) to Log Analytics | `e9c22e0d-1f03-44da-a9d5-a9754ea53dc4` | `kind` contains `functionapp` |

Both use `DeployIfNotExists`, send the `allLogs` category group, and name the setting `setByPolicy-LogAnalytics`, like `Deploy-Diag-LogsCat`.

There were three options:

- **A diagnostic setting in each workload's Terraform**, as ADR 0007's consequences allow for special cases. Each workload with a web app or Function App must remember it and look up the workspace.
- **The deprecated ALZ policies.** They still work, but they're on their way out of the library.
- **Custom assignments of the two built-in policies** at `alz`, next to `Deploy-Diag-LogsCat`.

## Decision

Assign both built-in policies at `alz`, as custom assignments in `platform/30-governance/lib/`: `Deploy-Diag-AppService` and `Deploy-Diag-FunctionApp`. `root_lite` adds them, and `main.tf` sets their `logAnalytics` parameter to the central workspace through `policy_assignments_to_modify`. The library's default values file doesn't list custom assignments, so `policy_default_values` doesn't reach them.

Workloads don't create diagnostic settings for web apps or Function Apps.

## Consequences

- Every App Service app and Function App under `alz` sends its logs to the central workspace, including apps that teams create outside Terraform. The trade-offs of ADR 0007 apply: the policy acts about 10 minutes after Azure creates the app, and a plan doesn't show the setting.
- `30-governance` creates six more resources: the two assignments, and Log Analytics Contributor for each identity at `alz` and on the workspace. `avm-ptn-alz` creates the roles, because the `logAnalytics` parameter has `assignPermissions`.
- The policies are free. Each app adds Log Analytics ingestion cost, and HTTP logs can be large for a busy app.
- The policies don't cover App Service plans. The deprecated `Deploy-Diagnostics-WebServerFarm` sent only metrics, with an empty logs list, so a plan has no logs for an `allLogs` policy to send.
- On each ALZ library upgrade, check whether Microsoft adds `microsoft.web/sites` to the initiative or to the library's own assignments. If it does, remove these two, so apps don't get two settings.
- Before you rely on `Deploy-Diag-LogsCat` for a new resource type, list the initiative's members with `az policy set-definition show`. A type that no policy covers gets no setting, and nothing warns you.
