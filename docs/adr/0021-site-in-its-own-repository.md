# 0021: Move the documentation site to its own repository

- **Status:** Accepted
- **Date:** 2026-12-10
- **Supersedes:** [0017](0017-documentation-site-outside-the-landing-zone.md), for where the site is built

## Context

[ADR 0017](0017-documentation-site-outside-the-landing-zone.md) kept the site's build in this repository: `site/` held the template, styles, diagrams, and hand-written pages, and `scripts/build-site.ps1` rendered them with the Markdown docs. [ADR 0020](0020-brand-home-and-product-sites.md) then made the site a brand home for every accelerator, not only Landing Zone.

That left two jobs in one repository:

- The landing zone is a public template. People clone it and tailor it, so it should hold only what a deployment needs.
- The site carries the brand: its home page, design, and other accelerators. It changes on its own schedule, and it isn't part of any deployment.

The site build also made every landing zone change pass the site's checks, such as a diagram shape for each landing zone, even in a clone that never builds the site.

## Decision

- Move `site/`, `scripts/build-site.ps1`, and the `site-design` skill to a separate site repository.
- The site keeps reading this repository's Markdown as its only source. It builds from a clone of this repository in a sibling folder, so `README.md`, `docs/`, and each module and example `README.md` stay where they are.
- This repository has no dependency on the site. `scripts/ship.ps1` no longer builds it.
- ADR 0013, ADR 0017, and ADR 0020 stay here as the record of how the site came to be.

## Consequences

- A clone of the landing zone needs only Terraform, the Azure CLI, TFLint, and Vale. Pandoc and Node.js are no longer prerequisites.
- The site's checks, such as broken links and a diagram shape for each landing zone, run only when the site builds. A change here can break the site, and you see it there, not here.
- When you add a landing zone, workload, or significant resource, the site needs a matching change in its own repository.
- Moving a doc in this repository can break a site link or a `discover` pattern in the site's navigation.
