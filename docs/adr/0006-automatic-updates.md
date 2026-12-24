# ADR 0006: Automatic updates, published in the game's own public repository

- Status: accepted
- Date: 2026-12-24
- Extends ADR 0005

## Context

ADR 0005 lets players update from the settings screen, but they have to think of it, and it
needs a second repository and a token, because it assumes a private game repository. This game's
repository is public, and updates should come by themselves.

## Decision

- **The game looks by itself:** the autoload `Updates` (`UpdatesService`) checks at the start
  and when the app comes back (at most every 15 minutes), and downloads a newer build in the
  background. The menu then shows "Install new version". A finished download is kept until it is
  installed. The setting "Load updates automatically" (on by default) switches it off. Failures
  stay quiet; the settings screen names them.
- **Never during a game:** nothing is shown or installed there, only in the menu, where the
  button takes its own room in the layout.
- **The last tap stays with the player:** Android shows its own confirmation for apps that don't
  come from a store.
- **Releases in the same repository** when there is no `RELEASES_TOKEN`: the workflow's own
  token is enough. A private game keeps the `-releases` repository of ADR 0005.

## Consequences

- One-time setup is only the signing key (three secrets).
- The workflow may write to this repository's contents (`contents: write`), for the release only.
- A download may use mobile data; Godot cannot tell. Hence the setting.
