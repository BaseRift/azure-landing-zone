# 0007: Diagnostic settings through policy

- **Status:** Accepted
- **Date:** 2026-11-25

## Context

Every resource with resource logs should send them to the central Log Analytics workspace in `10-management`. You can create the diagnostic settings in two ways:

- **In Terraform**, as part of each layer. Each plan then shows the settings, and they exist as soon as the resource does. But every layer needs code for them. Some AVM modules, such as `avm-ptn-alz-connectivity-hub-and-spoke-vnet`, have no input for them, so the layer has to add them next to the module.
- **Through Azure Policy.** `30-governance` already assigns `Deploy-Diag-LogsCat` at `alz`. It's the built-in initiative `0884adba-2312-4468-abeb-5422caed1038`, whose 139 member policies send the `allLogs` category group of each supported resource type to Log Analytics. It's enforced, and its managed identity has Log Analytics Contributor at `alz`.

The ALZ design principles favor policy: "Use Azure Policy to provide guardrails and ensure that the applications you deploy comply with your organization's security, governance, and regulatory controls." See [Policy-driven governance](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/design-principles#policy-driven-governance). The policy also covers resources that this repository never deploys, such as workload resources in landing zones.

## Decision

Let `Deploy-Diag-LogsCat` create diagnostic settings for platform and workload resources. Layers don't create their own, with one exception:

- `10-management` creates the workspace's own diagnostic setting in Terraform. The workspace is the destination for every other setting, so its own audit logs shouldn't depend on a policy that points at it.

After each apply that adds a resource with logs, check that the policy added its setting, `setByPolicy-LogAnalytics`. Each layer's README shows how.

## Consequences

- There's less code in each layer, and every resource gets the same setting, from one place.
- The policy acts 10 minutes after Azure creates or updates a resource, by default. Logs from those first minutes don't reach the workspace.
- On a fresh deployment, governance deploys last, so the policy doesn't exist yet when earlier layers create their resources. Those resources get their settings from a remediation task after the first governance apply. See [ADR 0004](0004-governance-last.md).
- A Terraform plan doesn't show the settings, and Terraform state doesn't track them. A missing setting shows up as noncompliance, not as a plan change.
- Logging depends on the assignment staying enforced. If someone sets `Deploy-Diag-LogsCat` to `DoNotEnforce`, new resources stop sending logs, and Terraform doesn't notice. Treat changes to that assignment in `30-governance` as high risk in review.
- The policy only covers types in the initiative, with the `allLogs` category group. If a resource needs specific categories, such as Azure Firewall structured logs in resource-specific tables, add that setting in Terraform and record why in the layer's README.

> [!NOTE]
> The initiative doesn't cover App Service apps or Function Apps. [ADR 0016](0016-app-service-diagnostics-through-policy.md) adds two assignments for them.