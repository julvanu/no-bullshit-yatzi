# Android builds and releases

The template builds three kinds of Android packages:

| Preset | Command | Output | Use |
|---|---|---|---|
| `Android APK` | `tools/export_android.sh` | `build/android/game-debug.apk` | debug build to install on your own device |
| `Android APK` | `tools/export_android.sh --release-apk` | `build/android/game-release.apk` | signed APK for you, friends and family, with in-game updates (CI publishes it on every merge, see below) |
| `Android Play` | `tools/export_android.sh --release` | `build/android/game-release.aab` | signed App Bundle for Google Play (Gradle build) |

Both target 64-bit ARM (`arm64-v8a`), API level 36 (Godot 4.8's default target SDK, which
Google Play requires for new apps and updates since 31 August 2026), and Android 12+ splash
screens. `tools/verify_android_package.py` checks every exported APK for 16 KB page size
support, which Google Play requires for apps that target Android 15 or newer.

## One-time setup (local machine)

1. `tools/install_godot.sh` (if not done) and `tools/install_export_templates.sh`.
   The template archive is about 1.4 GB; only the Android files (about 430 MB) are kept.
2. Android SDK. Either let the Godot editor install it (Editor Settings → Export → Android),
   or install Android Studio / the command-line tools and then:
   `sdkmanager "platform-tools" "build-tools;36.1.0" "platforms;android-36"`.
3. JDK 17 (for example Temurin 17).
4. Point Godot at both: Editor Settings → Export → Android → `Android SDK Path` and
   `Java SDK Path`. On a machine where Godot has never run, `ANDROID_HOME` and `JAVA_HOME` are
   picked up automatically.

## Debug build on your phone

1. On the phone: Settings → About phone → tap "Build number" 7 times; then Developer options →
   enable USB debugging (or Wireless debugging).
2. Connect it and check `adb devices`.
3. `tools/run_on_device.sh --export --logcat` exports, installs, starts the app and shows its log.

Debug builds are signed with Godot's debug keystore. An APK from CI is signed with a different
debug key than one built on your machine, so Android refuses to install one over the other:
uninstall first (`adb uninstall com.example.gametemplate`) or use the same keystore everywhere
via `GODOT_ANDROID_KEYSTORE_DEBUG_PATH`, `_USER` and `_PASSWORD`.

CI (`.github/workflows/ci.yml`, job "Android debug APK") builds the debug APK on every pull
request and push to `main`; download it from the run's artifacts.

## Sideload releases with in-game updates (you, friends and family)

Decisions: `docs/adr/0005-sideload-updates-from-a-public-releases-repo.md`,
`docs/adr/0006-automatic-updates.md`. Every merge to `main` runs
`.github/workflows/publish_apk.yml`:

1. It builds a signed release APK (preset `Android APK`) and stamps two values into it: the
   build number (also the Android version code; it only grows) and the address of the update
   information, `https://github.com/<owner>/<repo>/releases/latest/download/latest.json`.
2. It creates a release in **this repository** with the APK and `latest.json` (build, version,
   APK URL, SHA-256, size). The repository must be public. A private game sets the secret
   `RELEASES_TOKEN` and publishes to the public repository `<repo>-releases` instead (ADR 0005).
3. The game looks for a new build at its start and when it comes back to the foreground (at most
   every 15 minutes), downloads it, checks its size and SHA-256, and offers it in the menu:
   "Install new version" opens Android's installer. **Settings → Updates** does the same by hand
   and switches the automatic part off. Only builds published this way, on Android, do this.
   Saves and settings stay, because the update is signed with the same key.

### One-time setup per game

1. **Signing key** (the "Signing key" step below) and the secrets `ANDROID_KEYSTORE_BASE64`,
   `ANDROID_KEYSTORE_ALIAS` and `ANDROID_KEYSTORE_PASSWORD` in the game repository
   (Settings → Secrets and variables → Actions). Keep an offline backup of the keystore and
   its password: without them no installed copy can ever be updated again.
2. Merge a pull request (or run "Publish APK" by hand on `main`). The release appears on the
   repository's releases page.
3. Only for a private game repository: create `<owner>/<repo>-releases`, **public**, with a
   README, and a fine-grained token (resource owner = you, repository access = only
   `<repo>-releases`, permission **Contents: Read and write**, nothing else) as the secret
   `RELEASES_TOKEN`. When it expires, create a new one and replace the secret.

### Installing on a phone (once per person)

1. Uninstall any debug build of the game first (different signing key; this deletes its data).
   CI's debug APKs are each signed with a new throwaway key, so Android refuses to install one
   over another ("App not installed") and keeps the old one: uninstall before each of them.
2. Open the release page `https://github.com/<owner>/<repo>/releases/latest` on the phone,
   download the APK and open it. Android asks to allow installs from the browser: allow it once.
   Play Protect may warn about an unknown app; choose to install anyway.
3. From then on the game updates itself. Before the first update, Android asks once whether the
   game may install apps; the game explains this next to the button.

The menu shows which build is running: `v0.2.0 (12)`.

### Security notes

- Android installs an update only if it is signed with the same key, so a swapped or damaged
  APK is refused. The game also checks the SHA-256 from `latest.json`, accepts downloads only
  from the repository it was published in, over HTTPS, and only builds newer than its own.
- The APK contains no secrets. Like any APK, it can be unpacked; Godot scripts in it are easy
  to read. Never put keys or passwords into the game.
- Only merged pull requests are published (`tools/ci_merged_via_pr.sh`); the keystore and
  `RELEASES_TOKEN` are only available to this workflow on `main`.
- Anyone who has the link can download the APK. For a closed group, use Google Play's testing
  tracks instead (`Android Play`).
- Google Play forbids self-updating apps: the `Android Play` preset has no
  `REQUEST_INSTALL_PACKAGES` permission (guarded by `tests/unit/export_presets_test.gd`), and
  its builds carry no build number, so the update section stays hidden there.

## Before the first release of a game

- **Package name:** change `package/unique_name` in both presets (Project → Export, or
  `export_presets.cfg`) from `com.example.gametemplate` to your own reverse domain, for example
  `de.yourname.gamename`. Google Play rejects `com.example`. It can never change after the first
  upload.
- **Name and version:** `application/config/name` and `application/config/version` in
  `project.godot`. Increase `version/code` in both presets for every upload. (Sideload releases
  set the APK's version code automatically.)
- **Icons and splash:** `icon.svg` (192 px launcher icon), `assets/branding/android/`
  (adaptive icon layers, themed monochrome icon, Android 12 splash icon) and
  `assets/branding/logo.svg` (boot screen). Keep the splash icon and the boot screen logo the
  same size so the hand-over from the system splash to Godot is seamless.
- **Signing key** (once per game, keep it safe; losing it means you can't update the app unless
  you use Play App Signing with an upload key):

  ```bash
  keytool -genkeypair -v -keystore release.keystore -alias upload \
    -keyalg RSA -keysize 4096 -validity 10000
  ```

  Never commit the keystore or its password (`.gitignore` excludes `*.keystore` and `*.jks`).

## Release build

The version bump is a pull request like every other change (`docs/DEV_WORKFLOW.md`): branch
`chore/release-vX.Y.Z`, commit `chore: release vX.Y.Z`, pull request, merge. Then tag the merge
commit on `main` and build the release from that tag:

```bash
git switch main && git pull
git tag vX.Y.Z && git push origin vX.Y.Z
```

Locally:

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/secure/place/release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=upload
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='...'
tools/export_android.sh --release
```

The first release export installs Godot's Gradle build template into `android/build/`
(generated, not committed). Gradle needs internet access for its dependencies.

In GitHub Actions the workflow `.github/workflows/release.yml` does the same. It only runs when
started by hand and skips the build until these repository secrets exist:

| Secret | Content |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `base64 -w0 release.keystore` |
| `ANDROID_KEYSTORE_ALIAS` | key alias (`upload` above) |
| `ANDROID_KEYSTORE_PASSWORD` | keystore password |

There is no automatic upload to Google Play; upload the AAB in the Play Console (start with the
internal testing track).

## Play Store checklist

- Every player-facing feature has its skippable first-time guide
  (`docs/adr/0003-in-game-guides.md`).

- Target API level 36, 64-bit, 16 KB page sizes: built in (see above).
- Privacy policy URL and Data safety form: required even if the game collects no data.
- Content rating questionnaire, target audience, store listing (icon 512 px, feature graphic
  1024×500, screenshots).
- New personal developer accounts must run a closed test (at least 12 testers for 14 days)
  before production access.
