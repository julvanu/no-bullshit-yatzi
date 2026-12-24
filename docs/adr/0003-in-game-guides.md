# ADR 0003: Every game has a skippable first-time guide

- Status: accepted
- Date: 2026-12-20

## Context

Mobile players decide in the first minute whether they keep a game, and they do not read
manuals. Controls and special features that are not explained (a second-finger weapon, a shop,
an unlockable ability) stay undiscovered, and players quit. Players who already know the game
must not be slowed down by explanations they don't need.

## Decision

Every game made from the template ships a **short in-game guide** (tutorial) that explains the
gameplay and each special feature **the first time the player meets it**. The guide is part of
a feature's definition of done.

### Rules

1. **Always skippable.** Every guide step has a visible "Skip" button (touch target at least
   `touch_target` high). Android back, Escape and gamepad B skip as well. Skipping ends the whole
   guide and counts as seen. A guide never blocks the game.
2. **First time only.** Each guide is shown once per player and feature. Which guides were seen
   is saved (setting `guide/seen`) and survives restarts.
3. **Placement**, whatever fits the moment best:
   - an **intro overlay** before or on top of the start screen on the very first launch
     (the core idea and the basic controls),
   - **at the start of the first game or level** (how to play, goal, controls),
   - **in game, contextually**, when a feature is first used, reached or unlocked (a new weapon,
     a shop, a new enemy type, a boss).
4. **Short.** At most about three steps per guide, one short sentence each. Show, don't tell:
   point at the real control (highlight, arrow, hand animation) instead of describing it.
5. **Pause when needed.** A guide that covers the action stops the game (the node passed to
   `GuideOverlay.offer`) or appears at a calm moment.
6. **Do it right away.** If a step tells the player to do something and points at where, they can
   do it there at once, without pressing "Next" first; the guide notices and goes on by itself
   (`GuideStep.task`). Nothing else is possible meanwhile: only the guide's buttons and what the
   step asks for react. Steps that only explain let nothing through.
7. **Replayable.** The settings screen offers "Show guides again", which resets the seen state.
8. **Localized.** Guide texts are translation keys in `localization/strings.csv` (en, de).
9. **Tested.** Unit tests cover: shown the first time, not shown the second time, skip marks it
   seen, reset shows it again. A task: doing it moves the guide on, anything else does nothing.

### Where it lives

The guide content belongs to each game (`game/`). The game-independent parts were proven in
another game and moved into the template (2026-12-23): `ui/components/guide/` (`GuideOverlay`,
`GuideCard`, `GuideSpotlight`, `GuideStep`, `GuideBook`), the setting `guide/seen` and "Show guides
again" in the settings. Every game has them as `GameRoot.guides`; `game/yatzi_guides.gd` shows how
to use them.

## Consequences

- New players understand the game and its features without leaving it; experienced players lose
  at most one tap per guide.
- Each new player-facing feature costs a little extra work (guide text, translations, tests).
  The pull request template asks for it.
- The seen state is a user setting: resetting the settings to their defaults shows the guides
  again.
