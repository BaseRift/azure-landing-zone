# 0017: Build the documentation site here, and host it outside the landing zone

- **Status:** Superseded by [0021](0021-site-in-its-own-repository.md)
- **Date:** 2026-12-02
- **Supersedes:** [0013](0013-documentation-site.md)

## Context

[ADR 0013](0013-documentation-site.md) made two kinds of decision. The first kind is about how the site is built: plain HTML, CSS, JavaScript, and SVG, rendered by Pandoc from the repository's Markdown, with design tokens, interactive diagrams, and public-site checks. Those decisions still hold.

The second kind is about where the site runs: an Azure Static Web App in `workloads/corp-example-vm`, deployed by a Terraform provisioner. That decision caused three problems, all listed in ADR 0013's consequences:

- A public site sat in `alz-corp`, the management group for private workloads.
- Static Web Apps doesn't run in Poland Central, and West Europe refused new apps, so the site needed `eastus2` in `allowed_locations` and an `eus2` region code.
- The provisioner made Node.js and Pandoc prerequisites of a workload `terraform apply`.

The documentation site isn't part of the landing zone, so the landing zone's Terraform shouldn't deploy it. An earlier change removed the Static Web App from the workload.

## Decision

- Keep every build decision from ADR 0013: the Markdown stays the only source, `scripts/build-site.ps1` renders it into `site/dist/`, and the build keeps its public-site checks.
- Don't deploy the site from this repository's Terraform. The output in `site/dist/` is a static folder that any static host can serve.
- Keep `staticwebapp.config.json` and the Static Web Apps CLI for the local preview, so the security headers and the 404 page behave as they would on Azure Static Web Apps.

## Consequences

- No layer needs a region outside Poland Central, and `modules/naming` no longer has the `eus2` code.
- No public resource sits in `alz-corp`.
- A workload `terraform apply` needs only Terraform and the Azure CLI.
- The site has no host in this repository. Choosing one is on the [roadmap](../roadmap.md). If the host isn't Azure Static Web Apps, translate the headers in `staticwebapp.config.json` to that host's format.
