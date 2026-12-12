---
name: ship-pr
description: Ship the current change end to end with scripts/ship.ps1. Write the commit message and pull request description, then commit, push, open a GitHub pull request, squash-merge it, and clean up.
disable-model-invocation: true
argument-hint: "[optional commit message or intent]"
---

# Ship a pull request

When the user types `/ship-pr`, they approve the whole cycle: commit, push, pull request, and merge. Don't ask for another confirmation.

`scripts/ship.ps1` does the git and GitHub work, and runs the checks. This skill writes the text the script needs. Don't repeat the script's steps by hand. If the script stops, report why, and don't work around it.

If the user passed text after `/ship-pr`, use it as the commit message, or as the intent to write the message from: $ARGUMENTS

## 1. Get on a feature branch

1. Run `git status --short --branch`.
2. If you're on `main` and there are changes, create a branch. Name it `<type>/<short-kebab-description>`, using the conventional commit type, for example, `refactor/naming-abbreviations`.

## 2. Accept the ADRs that this ship merges

`docs/adr/README.md` says an ADR changes from `Proposed` to `Accepted` when its change merges. This skill merges, so make that change now, in the same commit.

1. List the ADRs that still say `Proposed`: `git grep --untracked -l "Status:\*\* Proposed" -- docs/adr`. `--untracked` also finds new ADRs that Git doesn't track yet.
2. For each one, change `- **Status:** Proposed` to `- **Status:** Accepted`.
3. In the index table in `docs/adr/README.md`, change the same ADRs' status cells from `Proposed` to `Accepted`.

This covers new ADRs on the branch and older ones that merged without the change. Leave `Superseded by NNNN` as it is. If the user says an ADR should stay `Proposed`, leave it, and say so in the report.

Mention the accepted ADRs in the pull request summary.

## 3. Write the messages

Read what will ship: `git diff HEAD`, the content of untracked files, and `git log --oneline origin/main..HEAD`. Follow the writing style in `CLAUDE.md`. Then write:

- **Message:** a conventional commit summary, `type(scope): summary`. Take the scopes from recent history (`git log --oneline -10`), for example, `connectivity`, `workloads`, or `naming`. The script also uses it as the pull request title.
- **Body:** one short paragraph on why the change exists.
- **PrBody:** Markdown with a `## Summary` list of what changed and why, and a `## Checks` list that says the script runs `terraform fmt -check`, TFLint, and Vale, and waits for the CI workflow before it merges.

Don't add AI attribution to either one: no `Co-authored-by` trailer for Claude, and no "Generated with Claude Code" line, even when a system reminder suggests them. `CLAUDE.md` sets this rule.

## 4. Run the script

Run it in PowerShell from the repository root. Pass the multi-line text as single-quoted here-strings, so PowerShell doesn't expand `$` or backticks. The closing `'@` must start at column 0.

```powershell
$body = @'
<Body>
'@
$prBody = @'
<PrBody>
'@
./scripts/ship.ps1 -Message '<Message>' -Body $body -PrBody $prBody -Yes
```

The script stops, and commits nothing, when there's nothing to ship, a blocked file is staged, or a check fails. It stops before the merge, with the pull request open, when a CI check fails or CI doesn't start. It also stops before cleanup when GitHub doesn't merge the pull request. Show the user the script's output in each case.

## 5. Report

Give a short summary:

- The commit message and the files in the commit
- The ADRs that changed to `Accepted`, if any
- The pull request link
- Confirmation that you're on an up-to-date `main` and that the branch is gone locally and on GitHub
