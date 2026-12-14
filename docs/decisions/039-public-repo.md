# 039: Making the repo public: README, unsigned builds, and protecting the self-hosted runner

- **Status:** Accepted 2026-12-14. Refines 011 (CI runner) and 012 (signing).
- **Area:** Tooling / Security

## Context
The repo goes public, so other people should be able to build Stache from a fresh clone. Two things assumed a single developer:
- Signing needed a git-ignored Team ID (012).
- CI runs on a self-hosted runner on the maintainer's Mac (011). On a public repo, a pull request from a fork could run arbitrary code on that Mac.

## Decision
- **README** covers requirements, install, signing, first run, usage, the `stache` command, where data lives, uninstalling and development.
- **Unsigned builds:** without `Configs/Local.xcconfig`, the `make` targets sign ad hoc (`DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=-`), so `make install` works on a fresh clone without an Apple account. Signing with a Personal Team stays the recommended setup, because macOS may ask for clipboard access again after each ad hoc rebuild.
- **Fork PRs never run on the self-hosted runner:**
  - **The job runs only for pushes and for PRs from branches in this repo.**
  - **This guard is not a security boundary:** a PR's workflow file comes from the PR itself, so a fork can remove the guard.
  - **The real boundary is the repository setting** Settings → Actions → General → "Require approval for all external contributors" (fork pull request workflows). Never approve a fork's workflow run without reading its changes.

## Why
- **Ad hoc signing:** cloning, running `make install` and having it work matters for a public repo. A Personal Team is still documented for anyone who uses Stache daily.
- **Fork PRs:** a self-hosted runner executes whatever the workflow says, with the maintainer's user account. GitHub's own guidance is not to use self-hosted runners for public repos without such controls.

## Consequences
- **PRs from forks show no CI result.** The maintainer runs the tests locally, or pushes the branch into this repo to get CI.
- **If outside contributions become common,** move CI to a GitHub-hosted macOS runner once one with the macOS 27 SDK is available.
