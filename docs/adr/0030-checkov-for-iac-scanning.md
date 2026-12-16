# 0030: Scan the Terraform code with Checkov

- **Status:** Accepted
- **Date:** 2026-12-16

## Context

CI checks that the code is formatted, valid, and linted, and that it holds no secrets. Nothing checks it for insecure settings, such as a storage account that allows public access or a network security group that's open to the internet. TFLint finds errors and deprecated syntax, not security misconfigurations.

Several open-source scanners do this job. We compared the ones that are still maintained, on December 16, 2026:

| Tool | Maintainer | Follows registry modules, such as AVM | Azure checks for Terraform | Notes |
|---|---|---|---|---|
| [Checkov](https://github.com/bridgecrewio/checkov) | Prisma Cloud | Yes, with `--download-external-modules true` | About 330 | Also scans GitHub Actions workflows. Has its own secret scanner. Package scanning needs a paid Prisma Cloud key. |
| [Trivy](https://github.com/aquasecurity/trivy) | Aqua Security | Yes, by default | About 70 | Also scans for secrets, vulnerable packages, container images, and licenses, and makes a software bill of materials. Its release and its GitHub Action were [compromised in March 2026](https://github.com/aquasecurity/trivy/security/advisories/GHSA-69fq-xp46-6x23). |
| [KICS](https://github.com/Checkmarx/kics) | Checkmarx | Only some AWS modules | About 150 | Has a generic password and secret query. |
| [PSRule for Azure](https://azure.github.io/PSRule.Rules.Azure/using-terraform/) | Microsoft | Reads plan JSON only | Uses the Azure Well-Architected Framework rules | The only tool that reads `azapi_resource`, but it doesn't read `azurerm` yet, and its Terraform support is experimental. |

[tfsec](https://github.com/aquasecurity/tfsec) moved into Trivy and gets no new work, and [Terrascan](https://github.com/tenable/terrascan) is archived, so we left them out. The check counts come from each repository's source tree, not from an official total.

Trivy has the most GitHub stars, but they count its whole scanner, and most of it scans containers. Among the scanners built for infrastructure as code, Checkov has the most stars and the most Azure checks for Terraform. We found no neutral source that ranks the tools by use, so we don't claim that any one is the most used.

Trivy and KICS do more than Checkov in some areas, such as secret scanning. We don't need that: gitleaks already scans every commit and the whole history, in CI and before each commit ([ADR 0025](0025-commit-the-demo-settings.md)). Two secret scanners would report the same finding twice.

We ran Checkov 3.4.15 on `modules/` with the registry modules downloaded, and on `.github/`:

- **Terraform: 180 resources, but only 58 checks ran.** The AVM modules we call create most resources with `azapi`, which no scanner that reads `.tf` files checks. Our own code has 3 `azapi` resources and 7 `azurerm` resources, all in `modules/bootstrap`.
- **25 of the 28 failures were `CKV_TF_1`,** which wants a commit hash in each module source. The other 3 were on the bootstrap state storage account: no private endpoint, no customer-managed key, and no classic read logging for blobs.
- **Workflows: 204 passed and 4 failed.** All 4 were `CKV_GHA_7`, which forbids inputs on `workflow_dispatch`. The deployment workflows need inputs to choose layers ([ADR 0024](0024-manual-deployment-workflows.md)).
- **A scan from the repository root found 4 more,** because it reads the demo's real values: the Basic firewall's threat intelligence mode, and three more settings on the state storage account.
- **A plan scan ran no checks at all.** A plan has the final values, so we also scanned the plan JSON of `20-connectivity` with `--framework terraform_plan`. 183 of its 184 resources were `azapi_resource`, and Checkov ran 0 checks. So Checkov doesn't run in the deployment workflows.

So today Checkov finds nothing that we'd fix. Its value is as a guard: it fails a pull request that adds an insecure `azurerm` resource or workflow setting, in this repository or in a customer's clone.

## Decision

**Scan the whole repository with Checkov in CI, with no Azure sign-in.** A scan from the root follows the demo's roots into `modules/`, with the demo's values.

- Download the registry modules, so Checkov checks the resources that AVM creates, not only our own code.
- Turn off Checkov's secret scanner. Gitleaks owns secrets.
- Also scan the GitHub Actions workflows, which Checkov supports at no extra cost.
- Run the official container image, pinned by digest, instead of a pip install. It's one immutable reference, like the actions we pin to a commit SHA.
- Keep the settings in `.checkov.yaml`. Skip a check there only when it's wrong for the whole repository, with a reason:
  - `CKV_TF_1`: registry modules take a version, not a commit hash, and we pin each AVM module to an exact one.
  - `CKV_GHA_7`: the deployment workflows run only by hand, and their inputs choose the layers.
  - `CKV_AZURE_216`: the demo's firewall is Basic, which [supports threat intelligence in alert mode only](https://learn.microsoft.com/azure/firewall/basic-features). The check is on a resource inside the AVM module, where an inline skip can't go.
  - `CKV_AZURE_135`: it crashes on the AVM WAF policy, which builds its rule sets with nested `dynamic` blocks. It only looks at the OWASP 3.1 and 3.2 rule sets, and the demo uses `Microsoft_DefaultRuleSet`.
- Skip a check for one resource with an inline `#checkov:skip=<ID>:<reason>` comment, next to the code. The state storage account skips six, for example because GitHub-hosted runners need public network access, and a private endpoint adds monthly cost. Nothing logs reads of the state yet, which the security baseline lists as a known gap.
- A new finding fails the pull request. The first scan had nothing to fix, so the job needs no soft-fail period.
- Upload the findings to GitHub code scanning, as SARIF, only when the repository is public (`github.event.repository.visibility == 'public'`). [Code scanning](https://docs.github.com/code-security/code-scanning/integrating-with-code-scanning/uploading-a-sarif-file-to-github) is free in public repositories, but a private one needs the paid GitHub Code Security. A private repository, or a customer's private clone, skips the upload and reads the findings in the job log. The check uses visibility, not a repository name, so it works in any clone. Code scanning lists only the alerts on the default branch, so CI also runs on each push to `main`. On a push, every job skips except Checkov, and Checkov runs only in a public repository. The pull request already ran the other checks on the same code, and a private repository has nothing to upload.

## Consequences

- **CI catches insecure settings before they reach Azure,** in `azurerm` resources and in the workflows.
- **Most resources aren't checked.** No scanner that reads `.tf` files has checks for `azapi_resource`, and AVM uses it for most resources. Azure Policy still audits what they deploy. PSRule for Azure reads `azapi_resource` from a plan, so we'll look at it again when its Terraform support is ready.
- **Code scanning doesn't list the checks we skip.** It opens an alert even for a result that Checkov marks as skipped, with its reason, so the job drops those results before the upload. The reasons stay in the code and in `.checkov.yaml`.
- **The public repository's code scanning list stays mostly empty.** A finding fails the pull request here, before the code syncs, so the public repository mostly shows that we scan the code. Only the Checkov job gets `security-events: write`, and only to upload the file.
- **A clean scan doesn't mean a secure deployment.** It's one check of many, next to Azure Policy and the [security baseline](../security-baseline.md).
- **Running Checkov on Windows needs care.** Version 3.4.15 failed when the downloaded modules were on another drive, and when Python didn't use UTF-8 (`PYTHONUTF8=1`). The container image avoids both.
- **Checkov doesn't see values that only a plan knows,** such as a setting that comes from a variable. Scanning a plan needs an Azure sign-in, so CI doesn't do it.
- **Each skipped check has a written reason** that a reviewer can read and challenge.
- **No added Azure cost.** Checkov is free under the Apache 2.0 license, and the job runs on the GitHub-hosted runners that CI already uses.
