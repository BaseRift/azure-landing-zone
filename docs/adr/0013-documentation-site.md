# 0013: A static documentation site, built from the repository's Markdown

- **Status:** Superseded by [0017](0017-documentation-site-outside-the-landing-zone.md)
- **Date:** 2026-12-01

## Context

BaseRift is a template that small and medium-sized companies can clone and tailor. Its design lives in READMEs, reference pages, and ADRs, which read well on GitHub but are hard to see as a whole. A prospective customer needs one place to see the architecture, the reasoning behind it, and what it costs.

The site must look like BaseRift, not like a generic docs theme. It must stay consistent as pages and components change. It also has to stay true to the docs, without a second copy to keep in step.

## Decision

- **Plain HTML, CSS, JavaScript, and SVG.** No framework or Node build. Pandoc renders the existing Markdown through one template, and `scripts/build-site.ps1` runs it. The Markdown stays the only source.
- **Consistency through tokens, one template, and a style guide.** `tokens.css` holds every design value, `build/template.html` holds the page shell, and `/styleguide.html` shows every component.
- **Interactive diagrams as inline SVG.** `diagram.js` inlines each SVG, so the theme tokens style it. Each clickable shape has an ID that `components.json` describes. The diagrams use the official [Azure architecture icons](https://learn.microsoft.com/azure/architecture/icons/), which Microsoft permits "in architectural diagrams, training materials, or documentation."
- **Azure Static Web Apps, Free plan, in `workloads/corp-example-vm`.** Behind `enable_static_web_app`, which defaults to `false`. It uses the AVM module `Azure/avm-res-web-staticsite`.
- **Deploy from Terraform.** A `terraform_data` resource builds the site and uploads it with the Static Web Apps CLI, when the content changes.
- **Public-site checks in the build.** The build fails on any GUID that isn't a known public Microsoft ID, on links that still point at a `.md` file, and on inline styles. Links to files the site doesn't publish become plain text, so the site never links to the private repository.

## Consequences

- Static Web Apps doesn't run in Poland Central. `site_location` defaults to West Europe, the only European region that offers it, but Azure refused new Static Web Apps there for this subscription: "The selected region is currently not accepting new customers." So this deployment uses East US 2, and `30-governance` lists `eastus2` in `allowed_locations`. Only the control plane is in the US. Static Web Apps serves the content from global edge locations, and the site holds no personal data.
- A public site in a corp landing zone breaks the rule that `alz-corp` is for private workloads. `Deny-Public-Endpoints` doesn't cover Static Web Apps, so no policy blocks it. The site should move to an online landing zone when one exists.
- HashiCorp calls provisioners a [last resort](https://developer.hashicorp.com/terraform/language/resources/provisioners/syntax). One `terraform apply` creates the app and uploads the site, but Node.js and Pandoc become deploy-time prerequisites. A failed upload marks the resource as tainted, so the next apply retries it. A GitHub Actions deploy can replace the provisioner later.
- The deployment token never reaches a file or the console. Terraform passes it to the CLI as an environment variable and treats it as sensitive.
- The Free plan has no SLA and no custom authentication. A public docs site needs neither.
