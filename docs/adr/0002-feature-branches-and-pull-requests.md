# ADR 0002: Feature branches, merged only through pull requests

- Status: accepted
- Date: 2026-12-20

## Context

The template and the games made from it are developed by one person together with AI coding
agents. Agents work fast and in large steps; a direct commit to `main` skips the review and the
CI gate (`tools/check.sh`, debug APK build), and a broken `main` is copied into every new game
created from the template.

## Decision

- All work happens on **feature branches** (`<type>/<topic>`, for example `feat/hangar-shop`;
  Claude Code uses `claude/...`).
- When a feature is implemented and `tools/check.sh` passes, the pull request is **opened
  automatically** (AI agents do it without asking).
- **Merging is manual:** only the repository owner merges, after review; no agent merges and
  auto-merge stays off.
- Changes reach `main` **only through a merged pull request** with green CI. No direct commits
  or pushes to `main`, no hotfix exception. Releases are pull requests as well; the release tag
  is set on the merge commit.
- Every game made from the template inherits this workflow (`docs/DEV_WORKFLOW.md`, the
  pre-commit hooks, the CI check and the pull request template come with the template).

## Enforcement

Server-side branch protection needs GitHub Pro for private repositories, so the template
enforces the rule in layers that work on every plan:

- local hooks from `pre-commit install`: `no-commit-to-branch` (main) and a pre-push hook
  (`tools/no_push_to_main.sh`),
- a CI job that fails when a commit reaches `main` without a merged pull request,
- deny rules for `git push` to `main` and `gh pr merge` in `.claude/settings.json`, and the
  rules in `CLAUDE.md`.

When a repository gets branch protection, add a ruleset for `main` (require pull request and
status checks, block force pushes) as described in `docs/DEV_WORKFLOW.md`.

## Consequences

- Every change has a reviewable diff, a CI run and a place for discussion.
- `main` stays releasable and is always a good base for a new game.
- Small overhead for tiny changes (one branch, one pull request). Accepted.
- Without server-side protection the local hooks can be bypassed (`--no-verify`, a clone without
  `pre-commit install`); the CI job makes such a push visible as a failed run on `main`.
