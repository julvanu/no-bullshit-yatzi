---
name: release
description: Prepare an Android release of a game built from this template - version bump, checks, signed AAB, tag and Play Console steps. Use when the user wants to publish, release or upload a build to Google Play, or asks for a release checklist.
---

# Release a game version

Background and one-time setup (keystore, SDK, secrets): `docs/RELEASE.md`. Never commit a
keystore, a password or `export_credentials.cfg`, and never print secrets.

1. Pre-flight:
   - `package/unique_name` in `export_presets.cfg` is not `com.example.*`.
   - `tools/check.sh` passes; the working tree is clean.
   - `docs/PERFORMANCE.md` checklist was done on a real device.
   - Every player-facing feature has its skippable first-time guide
     (`docs/adr/0003-in-game-guides.md`).
2. Branch: `git switch main && git pull && git switch -c chore/release-vX.Y.Z`. Never commit
   the release on `main` (`docs/DEV_WORKFLOW.md`).
3. Version: ask the user for the new version name (for example `1.2.0`). Set
   `application/config/version` in `project.godot` and increase `version/code` in **both**
   presets of `export_presets.cfg` (it must grow with every upload).
4. Build:
   - Locally: the user sets `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`,
     then `tools/export_android.sh --release` → `build/android/game-release.aab`.
   - Or GitHub: Actions → Release → Run workflow (needs the secrets from `docs/RELEASE.md`);
     the AAB is the run's artifact.
5. Commit `chore: release vX.Y.Z` on the branch, push it and open a pull request right away.
   The user merges it manually. After the merge: tag the merge commit, `git switch main && git pull && git tag vX.Y.Z
   && git push origin vX.Y.Z`. Build the uploaded AAB from that tagged commit.
6. Play Console (the user does this): upload the AAB to internal testing first, fill in release
   notes, then promote. For a new app: store listing, privacy policy, Data safety form, content
   rating, and for new personal accounts the closed test before production.

Report what was done and what the user still has to do in the Play Console.
