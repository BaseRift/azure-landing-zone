# 0020: A BaseRift home page, with each accelerator's site under its own path

- **Status:** Accepted
- **Date:** 2026-12-04

## Context

BaseRift is becoming a family of accelerators: tested, working solutions that we apply and tailor in a customer's environment. An accelerator can hold Azure infrastructure, application code, and sample apps. Landing Zone is available, and API-led Integration is in development, with sample apps. We call them accelerators, not products, because a product suggests vendor support and service levels that a small consultancy doesn't offer, and not architectures, because they hold implementations as well as designs. The site from [ADR 0013](0013-documentation-site.md) and [ADR 0017](0017-documentation-site-outside-the-landing-zone.md) is all about Landing Zone: its home page, header, and footer describe one accelerator.

A visitor needs a page about BaseRift as a whole: what it builds, which accelerators exist, how an engagement works, the blog, and how to get in touch. Each accelerator still needs its own site for its docs, decisions, and diagrams.

There are two common ways to split them:

- **One host, a path for each accelerator:** `baserift.com/` for the brand, and `baserift.com/landing-zone/` for the accelerator.
- **A subdomain for each accelerator:** `landingzone.baserift.com`.

No Microsoft Learn or HashiCorp source covers this choice, so the decision below is our own opinion.

## Decision

- The BaseRift home page is the site's root, `/`. It's brand-level: it lists every accelerator and doesn't reuse an accelerator's art.
- The Landing Zone site moves under `/landing-zone/`. Every docs page, ADR, and diagram link moves with it, for example `/landing-zone/docs/adr/index.html`.
- One build, one template, and one design system serve both parts. Shared files stay at the root: `/assets/` and `/diagrams/`.
- Pages with `brand: true` get the BaseRift header and footer. Every other page gets the Landing Zone ones. In the Landing Zone header, the wordmark links to `/`, and the accelerator name links to `/landing-zone/`.
- The 404 page and the style guide serve the whole site, so they stay at the root with the BaseRift header.
- The GitHub and email addresses live once, in the `links` in `site/nav.json`. The template and the hand-written pages read them from there.

We chose paths over subdomains: one host, one Content Security Policy, one set of headers, and one build. A subdomain needs a second host or more DNS and routing, and a separate copy of the shared assets.

## Consequences

- Links to the old addresses, such as `/guide.html`, return the 404 page. The site isn't published yet, so no visitor has them. The 404 page points to `/landing-zone/`.
- The base path `/landing-zone` appears in several places: the build script, which passes it to the Lua filter, the template, the hand-written pages, `components.json`, and one fallback in `diagram.js`. The build's link check fails when any of them misses it.
- A second accelerator's site needs its own header variant and base path. Today the template knows one accelerator. When API-led Integration gets its site, decide whether the template takes the accelerator from front matter.
- The blog has no page yet. The home page shows placeholder posts until the first one is published.
- Moving an accelerator to a subdomain later means a redirect from its old path. The pages don't change, because each accelerator's site already lives under one path.
