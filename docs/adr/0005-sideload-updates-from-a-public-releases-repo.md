# ADR 0005: Sideload releases with in-game updates from a public releases repository

- Status: accepted (extended by ADR 0006)
- Date: 2026-12-20

## Context

Games go through up to three phases:

1. only the developer plays and develops,
2. first releases for the developer, friends and family, who should update easily from inside
   the game (basic protection against common threats is enough; they may read the code),
3. maybe Google Play, for untrusted players.

The game repositories are private. Options considered: a read-only GitHub token inside the app
(any APK holder could read the whole repository and its history, and a revoked token stops all
updates), Obtainium (a separate app, needs a token on each phone), Firebase App Distribution
(Firebase SDK and project, email invitations), and Google Play testing tracks (a $25 developer
account and a Google account per tester).

## Decision

For phases 1 and 2, every merge to `main` publishes a signed APK to a **public repository
named like the game repository plus `-releases`** (`.github/workflows/publish_apk.yml`). The
game updates itself from the settings screen (`AppUpdater`, `UpdateSection`):

- CI stamps each build with its build number (= Android version code) and the URL of
  `latest.json` in the releases repository. Builds without these (local, Play) hide the feature.
- The game downloads `latest.json`, offers newer builds, downloads the APK from the releases
  repository only, verifies size and SHA-256, and hands it to Android's package installer
  (`OS.shell_open` → Godot's FileProvider). No native plugin and no Gradle build are needed.
- Android itself refuses updates that are not signed with the game's key.
- Only merged pull requests are published; the signing key and the release token are
  repository secrets.

For phase 3, the `Android Play` preset stays free of the self-updater (Play forbids it); a Play
release would use Play's own update mechanism.

## Consequences

- No secrets in the app, nothing to rotate in installed copies, no cost, no third-party service
  beyond GitHub. The game repository stays private.
- Anyone with the link can download the APK and read its scripts; accepted for phases 1 and 2.
- Each person allows "install unknown apps" once, and confirms each update in Android's dialog.
- Losing the signing key means installed copies can never be updated; keep an offline backup.
- Every merge reaches all players. If friends need a calmer pace later, add a second channel
  (for example releases only for tags).
