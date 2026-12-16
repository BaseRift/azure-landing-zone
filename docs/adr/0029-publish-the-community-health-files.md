# 0029: Publish the community health files

- **Status:** Accepted
- **Date:** 2026-12-16

## Context

`.github/` held a contributing guide, a security policy, two issue forms, and a pull request template. All of them were written for people who use the public repository: how to report a bug, ask a question, or report a vulnerability. But the sync published only the workflows from `.github/`, so public readers never saw these files, and the issue links in the guide pointed to forms that didn't exist there.

The contributing guide also held the maintainers' runbook for the private repository: how to ship a change, sync the public repository, and cut a release. A page named "Contributing" isn't where a reader expects a private runbook.

GitHub shows community health files to visitors: it links the contributing guide when someone opens an issue or a pull request, and the security policy on the repository's **Security** tab ([Creating a default community health file](https://docs.github.com/communities/setting-up-your-project-for-healthy-contributions/creating-a-default-community-health-file)).

## Decision

**Publish the community health files, and move the runbook to a private page.**

- `CONTRIBUTING.md` keeps what anyone can use: how to open an issue, the repository layout, the tools, and the checks to run.
- `SECURITY.md`, the issue forms, and the pull request template go public unchanged.
- The ship, sync, and release steps move to a runbook page in the private repository. The sync blocks it.
- `CODEOWNERS` stays private. It only matters with branch protection, and the public repository changes only through syncs.

## Consequences

- **Public readers get the issue forms and the security policy** that the README and the contributing guide already describe.
- **The contributing guide matches its name.** It no longer mixes the private runbook with the public guide.
- **The pull request template shows on outside pull requests** in the public repository, and says that the maintainers close them without review. Sync pull requests write their own description, so the template doesn't affect them.
- **These files are public,** so the sync's leak checks cover them, like every other public file.
