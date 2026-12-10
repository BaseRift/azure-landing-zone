<!--
This repository doesn't accept outside contributions yet, so the maintainers close pull requests from other people without review.
To report a bug or ask a question, open an issue instead. See .github/CONTRIBUTING.md.
-->

## What and why

## Checks

- [ ] `terraform fmt -check -recursive`, `tflint --recursive`, and Vale pass.
- [ ] `terraform test` passes in each changed module that has tests.
- [ ] New cost is behind an `enable_<feature>` flag, and the module's `README.md` lists it.
- [ ] A significant design decision has an ADR, and `CHANGELOG.md` lists module changes under `[Unreleased]`.
