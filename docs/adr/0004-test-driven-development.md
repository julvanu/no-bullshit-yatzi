# ADR 0004: Test-driven development for every feature and bug fix

- Status: accepted
- Date: 2026-12-20

## Context

Tests that are written after the code tend to describe what the code happens to do, not what
it should do. They pass on the first run, so nobody knows whether they would have caught the
problem. A typical case: a test for "the level waits until the last item is collected"
passes while the wait is broken, because it only checks the first seconds of a level, the one
case where the bug does not show. A test that fails first, for the right reason, proves that
it can find the problem.

## Decision

Every new feature and every bug fix is developed **test first** (test-driven development):

1. **Red.** First write a test that describes the goal: the feature working, or the bug fixed
   (for a bug, reproduce exactly what the user saw). Run it and see it **fail for the right
   reason**: an assertion about the behaviour, not only a missing function. If needed, add
   empty stubs of the new API first so the test compiles and fails on behaviour.
2. **Green.** Implement the feature or fix until the test passes. Run the test again after
   each change; when it still fails, change the code (or fix a test that turns out to be wrong
   about the goal, and say why), and repeat until it passes.
3. **Refactor.** Clean up the code and the test while everything stays green, then run all
   gates (`tools/check.sh`).

### Rules

- Applies to people and AI agents (Claude Code) alike, in the template and in every game made
  from it.
- Test at the level where the goal shows: a unit test for rules and logic (`tests/unit/`), an
  integration test for flows and screens (`tests/integration/`), driving the real scene where
  the bug was seen. Visual work also gets a look at `tools/screenshot.sh`, because a test can
  pass while the screen still looks wrong; when a screenshot finds such a gap, tighten the test
  first, then fix it.
- A bug fix is not done without a test that failed before the fix and passes after it.
- What cannot be tested automatically (for example the real Android keyboard or a device-only
  API) gets a test for the logic behind it (the injected or computed values), and the pull
  request says what remains to check by hand.
- The pull request says how the test failed before the change ("How it was tested").

## Consequences

- Each change starts slower but ends with a test that is known to catch its problem.
- Public APIs grow small seams for tests (static helpers, injected values, accessors), in line
  with the template's dependency injection.
- The pull request checklist has an item for it.
