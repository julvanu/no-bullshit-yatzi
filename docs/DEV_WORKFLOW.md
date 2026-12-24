# Development workflow

Every change, however small, is developed on a **feature branch** and reaches `main` **only
through a merged pull request**. Nobody commits or pushes to `main` directly: not people, not
AI agents, not release steps. This applies to the template and to every game made from it.
Decision and rationale: `docs/adr/0002-feature-branches-and-pull-requests.md`.

## The loop

```bash
git switch main && git pull                 # start from the latest main
git switch -c feat/level-select             # one branch per feature or fix
# write a test for the goal, run it: it must fail (red)
# implement until it passes (green), then clean up (refactor)
# ... commit in small Conventional Commits ...
tools/check.sh                              # must pass before every commit
git push -u origin feat/level-select
# open a pull request against main (GitHub web, or `gh pr create`)
```

1. **Branch** from the latest `main`. Name: `<type>/<short-topic>` with the Conventional Commit
   type, for example `feat/hangar-shop`, `fix/boss-hitbox`, `docs/release-guide`,
   `chore/godot-4.8.1`. Branches created by Claude Code start with `claude/`.
2. **Test first** (test-driven development, `docs/adr/0004-test-driven-development.md`): for
   every feature and bug fix, first write a test that shows the goal is reached (for a bug:
   reproduce it), run it and see it fail for the right reason. Then implement and rerun the
   test until it passes, then refactor with all gates green.
3. **Commit** on the branch: Conventional Commits (`feat:`, `fix:`, `docs:`, `chore:`, `test:`,
   `refactor:`, `ci:`), `tools/check.sh` green before each commit.
4. **Pull request** against `main`, opened as soon as the work is done and `tools/check.sh`
   passes. AI agents (Claude Code) open it automatically, without asking. Fill in
   `.github/pull_request_template.md`: what and why, how it was tested, screenshots for visual
   changes, how the new test failed before the change, and the in-game guide for new player-facing features
   (`docs/adr/0003-in-game-guides.md`). The PR title is a Conventional Commit, because it
   becomes the commit message when the PR is squashed.
5. **CI** (`.github/workflows/ci.yml`) runs `tools/check.sh` and builds the debug APK for every
   pull request. Merge only when it is green.
6. **Review** the diff (yourself, a second person or `/code-review` in Claude Code). **Merging
   is always triggered manually by the repository owner**, with a merge commit or a squash.
   Agents never merge and never enable auto-merge. Delete the branch afterwards.
7. One topic per pull request. Keep it small enough to review in one sitting; split large
   features into several pull requests that each leave `main` working.

## Guards

GitHub branch protection and rulesets need GitHub Pro (or a public repository) for private
repositories. Until a repository has them, these guards enforce the rule:

| Guard | What it does |
|---|---|
| `pre-commit install` | installs two local hooks: `no-commit-to-branch` refuses commits on `main`, `tools/no_push_to_main.sh` refuses pushes to `main` |
| CI job "Merged via pull request" | on every push to `main`, fails unless the pushed commit is the merge commit of a merged pull request |
| `.claude/settings.json` | denies `git push` to `main` and `gh pr merge` for Claude Code |
| `CLAUDE.md` | tells AI agents the same rules |

Where branch protection is available (GitHub Pro, Team or a public repository): Settings →
Rules → Rulesets → new branch ruleset for `main` with "Require a pull request before merging",
"Require status checks to pass" (job `Format, lint, parse, tests`) and "Block force pushes".
Also tick Settings → General → "Automatically delete head branches".

## Releases

A release is a pull request too: the version bump goes on a branch `chore/release-vX.Y.Z`, is
merged through a pull request, and the tag `vX.Y.Z` is set on the merge commit in `main`
afterwards (`docs/RELEASE.md`). Tags are not branches; pushing a tag is allowed.

Once a game has its releases repository (`docs/RELEASE.md`, "Sideload releases"), **every
merge to `main` is published** as a new APK that players can install from the game's settings.
Merge only what you want on everyone's phone.

## Emergencies

There is no hotfix exception. An urgent fix is a small `fix/...` branch and a pull request; it
can be merged as soon as CI is green.
