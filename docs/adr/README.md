# Architecture decision records

An architecture decision record (ADR) captures one significant design decision: the context, the decision, and its consequences. ADRs explain *why* the code looks the way it does, which the code itself can't tell you.

## How to write an ADR

1. Copy the structure of an existing ADR.
2. Name the file `NNNN-short-title.md`, using the next free number.
3. Keep it to about one page: context, decision, and consequences.
4. Start with the status `Proposed`, and change it to `Accepted` when the change merges. The `/ship-pr` skill does this for you, in the commit it merges. When you ship by hand, change it yourself.
5. Add a row to the index below.

Don't edit an accepted ADR to change the decision. Write a new ADR that supersedes it, and change the old one's status to `Superseded by NNNN`.

## Index

| ADR | Title | Status |
|---|---|---|
| [0001](0001-naming-convention.md) | Naming convention | Accepted |
| [0002](0002-local-state-first.md) | Local Terraform state first | Accepted |
| [0003](0003-trimmed-alz-library.md) | Trimmed ALZ library on avm-ptn-alz | Accepted |
| [0004](0004-governance-last.md) | Deploy governance last | Accepted |
| [0005](0005-separate-platform-subscriptions.md) | Full CAF platform hierarchy with separate platform subscriptions | Accepted |
| [0006](0006-one-state-per-layer.md) | One Terraform state per platform layer | Accepted |
| [0007](0007-diagnostics-through-policy.md) | Diagnostic settings through policy | Accepted |
| [0008](0008-landing-zones-before-vending.md) | Landing zones before subscription vending | Accepted |
| [0009](0009-spoke-dns-links-first.md) | Spoke name resolution with links first | Accepted |
| [0010](0010-egress-through-hub-firewall.md) | Internet egress through Azure Firewall Basic in the hub | Accepted |
| [0011](0011-point-to-site-vpn-with-entra-id.md) | Point-to-site access with Microsoft Entra ID sign-in | Accepted |
| [0012](0012-spoke-module.md) | One module for every spoke's hub integration | Accepted |
| [0013](0013-documentation-site.md) | A static documentation site, built from the repository's Markdown | Accepted |
