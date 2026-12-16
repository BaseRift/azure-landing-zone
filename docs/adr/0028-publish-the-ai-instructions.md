# 0028: Publish the coding assistant's rules, and disclose its use

- **Status:** Accepted
- **Date:** 2026-12-16

## Context

The maintainer builds the accelerator with AI assistance, working with Claude Code, which reads its project rules from `CLAUDE.md` at the repository root ([How Claude remembers your project](https://code.claude.com/docs/en/memory.md)). Those rules set the bar for every change: exact version pins, a price check before each resource, secure defaults, an ADR for each significant choice, and no `terraform apply` until a person says yes.

Until now, `CLAUDE.md` stayed private, and the public repository didn't say that AI assists. Readers who evaluate a landing zone want to know how the team builds and reviews it. The rules are also useful on their own: a company that tailors the accelerator can reuse them, with or without an AI assistant.

`CLAUDE.md` also held private details: the dev repository, the public sync, the release skills, and private files such as the backlog and the blog ideas.

## Decision

**Publish `CLAUDE.md`, and say in the README how the project uses AI.**

- Split the instructions. `CLAUDE.md` keeps the rules that apply to any clone: the project, writing style, safety, architecture, and technical rules. The private workflow moves to a rules file that stays in the private repository. Claude Code loads project rule files at launch, so the assistant still gets every rule.
- Add a "Built with Claude Code" section to the README. It names the assistant, says what it writes, and says that a person reviews every change.
- Keep commits and pull requests free of per-commit AI attribution. The README discloses it once, for the whole project.
- The public sync allows `CLAUDE.md` and the name Claude. It still blocks the private rules and skills, the backlog, the blog ideas, the private scripts, and the dev repository's name.

## Consequences

- **Readers see how the project is built.** The README says AI assists, and `CLAUDE.md` shows the rules it follows.
- **Customers get a reusable rule set.** A clone gets `CLAUDE.md` and can tailor it.
- **`CLAUDE.md` is a public file.** Like any public file, it must not name private files or the dev repository, and the sync's leak checks cover it.
- **Two files hold the rules.** A new rule goes to `CLAUDE.md` when it applies to any clone, and to the private rules when it's about the private workflow.
