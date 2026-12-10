# Security policy

## Report a vulnerability

Don't report security problems in a public issue. Report them privately through [GitHub private vulnerability reporting](https://github.com/BaseRift/azure-landing-zone/security/advisories/new) instead.

Include as much of this as you can:

- The module, layer, or file that's affected.
- What an attacker could do, and what they'd need first.
- Steps or configuration that show the problem.

The maintainers confirm that your report arrived, and keep you updated while they work on a fix.

## What's in scope

- Insecure defaults in the modules and the demo deployment, such as a public endpoint, a missing policy, or a role that's broader than it needs to be.
- Secrets, keys, or identifiers that the code or docs expose.

[Security baseline and known gaps](../docs/security-baseline.md) lists the gaps that the BaseRift Landing Zone Accelerator leaves open on purpose. They aren't vulnerabilities, but report one if it's riskier than the page says.

## Supported versions

Only the latest release gets security fixes. See the [changelog](../CHANGELOG.md).
