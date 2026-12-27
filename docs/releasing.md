# Release Guide

This guide covers the automated GitHub Release workflow, Android signing,
versioning and the manual steps only you can do. Commands are for you to run
when you choose. Nothing here pushes a tag, creates a release or submits to
Google Play unless you run it.

For local setup and manual builds, see [building.md](building.md).

## 1. How releases work

- **CI** (`.github/workflows/ci.yml`) runs on pull requests and pushes to
  `main`/`master`. It checks formatting, runs `flutter analyze` and
  `flutter test`, builds a debug APK and uploads it as `debug-apk` (7 days).
  It has read-only repository permission.
- **Release** (`.github/workflows/release.yml`) runs when you push a tag that
  matches `vMAJOR.MINOR.PATCH` (for example `v1.0.0`), or when you start it
  manually from **Actions → Release → Run workflow**.
- A tag push creates a **published** release only if all verification,
  signing and build steps pass. A manual run always creates or updates a
  **draft** release.
- Workflow permissions are least privilege: the workflow default is
  `contents: read`; only the final `publish` job gets `contents: write` to
  create the release with the built-in `GITHUB_TOKEN`. No personal access
  token is needed.
- Pinned tools/actions match CI: Flutter `3.50.4`, Java 17 (Temurin), and
  third-party actions pinned to full commit SHAs.

### Release jobs

1. **`verify`** (read-only)
   - Checks `pubspec.yaml` version format `MAJOR.MINOR.PATCH+BUILD`.
   - On a tag push, requires the tag to equal `v` + the version before `+`.
   - Blocks duplicate releases: any existing release for the tag fails a tag
     push; a manual run is blocked if a published release already exists, but
     may update an existing draft.
   - Runs `dart format --output=none --set-exit-if-changed lib test`,
     `flutter analyze` and `flutter test`. A failure stops the run before
     building.
2. **`build`** (read-only)
   - Checks the four signing secrets. A tag push stops here if any secret is
     missing, so a debug-signed build is never published as production.
   - Decodes the keystore to a temporary runner file and verifies it with
     `keytool` (wrong password or alias fails early).
   - Builds the universal APK, per-ABI split APKs and the AAB with
     `flutter build`.
   - Renames files with the app name, version and CPU type.
   - Verifies every APK with `apksigner verify --print-certs`: all APKs must
     use the same signing certificate; a signed build must not use
     `CN=Android Debug`.
   - Checks the universal APK's `versionName` and that it contains both
     `arm64-v8a` and `armeabi-v7a` with `aapt2 dump badging`.
   - Checks the AAB certificate with `keytool -printcert -jarfile` on signed
     builds.
   - Writes `ClockoutTimer-<version>-SHA256SUMS.txt`, uploads the artifacts
     and deletes the temporary keystore and certificate dumps.
3. **`publish`** (`contents: write`, only after verify and build pass)
   - Downloads the artifacts.
   - Calls GitHub's `releases/generate-notes` API for the tag, then prepends a
     download table to the generated notes. The notes describe changes since
     the previous release; on the first release they describe the full
     history.
   - Creates or updates the GitHub Release, attaches every file in `dist/`,
     and marks manual runs as drafts.

## 2. Release assets

For `pubspec.yaml` version `1.2.3+4` and tag `v1.2.3`:

| File | Purpose |
| --- | --- |
| `ClockoutTimer-1.2.3-universal.apk` | One APK for every supported CPU type (arm64-v8a, armeabi-v7a, x86_64). Best default for direct install. |
| `ClockoutTimer-1.2.3-arm64-v8a.apk` | Smaller APK for most modern phones (64-bit ARM). |
| `ClockoutTimer-1.2.3-armeabi-v7a.apk` | Smaller APK for older 32-bit ARM phones. |
| `ClockoutTimer-1.2.3-x86_64.apk` | APK for emulators, Chromebooks and Intel devices. |
| `ClockoutTimer-1.2.3-release.aab` | Android App Bundle for Google Play Console. Not directly installable. |
| `ClockoutTimer-1.2.3-SHA256SUMS.txt` | SHA-256 checksums for all five files above. |

All APKs are signed with the same key. Install only one APK variant per
device. Users can verify downloads in the folder where they saved them:

```bash
sha256sum -c ClockoutTimer-1.2.3-SHA256SUMS.txt
```

GitHub also shows a SHA-256 digest for each release asset on the Releases
page.

For a manual run without signing secrets, every APK/AAB name gets a
`-DEBUG-SIGNED` suffix, for example
`ClockoutTimer-1.2.3-universal-DEBUG-SIGNED.apk`, and the release body starts
with a warning that it is a draft test build.

## 3. One-time setup

1. **Create and push the repository** (if you have not already):
   ```bash
   git remote add origin https://github.com/stary83/clockout-timer.git
   git branch -M main
   git push -u origin main
   ```
2. **Enable GitHub Actions**:
   - Repository → **Actions**. If prompted, accept enabling workflows.
   - Organization policies must allow the actions used: `actions/checkout`,
     `actions/setup-java`, `subosito/flutter-action`,
     `actions/upload-artifact`, `actions/download-artifact`,
     `softprops/action-gh-release`.
3. **Allow the release token to write releases**:
   - Repository → **Settings → Actions → General → Workflow permissions**.
   - The workflows declare their own permissions, so the default can stay
     read-only. If an organization forces read-only tokens, `publish` fails
     with 403; allow write access for this repository or create releases
     manually instead.

## 4. Signing setup (required for production releases)

Android keys have two roles. They are not interchangeable:

- **Direct-install APK key**: signs APKs users install from GitHub Releases.
  Keep a safe backup. Updates must be signed with the same key.
- **Play Console upload key**: signs the AAB uploaded to Google Play. With
  Play App Signing (default), Google keeps the app signing key.

One keystore can serve both roles, but back it up safely. Losing a
direct-install key prevents updates to already installed apps.

### 4.1 Create the keystore (you run this; never commit it)

```bash
keytool -genkeypair -v -keystore clockout-release.jks -keyalg RSA -keysize 4096 \
  -validity 10000 -alias clockout
```

Store `clockout-release.jks` outside the repository.

### 4.2 Add four GitHub repository secrets

Create a single-line base64 copy, then delete it after adding the secret:

```bash
# Linux
base64 -w0 clockout-release.jks > clockout-release.b64
# macOS (no -w flag)
base64 < clockout-release.jks | tr -d '\n' > clockout-release.b64
```

GitHub → repository → **Settings → Secrets and variables → Actions → New
repository secret**:

| Secret name | Value |
| --- | --- |
| `RELEASE_KEYSTORE_BASE64` | contents of `clockout-release.b64` |
| `RELEASE_KEYSTORE_PASSWORD` | keystore password |
| `RELEASE_KEY_ALIAS` | key alias (for example `clockout`) |
| `RELEASE_KEY_PASSWORD` | key password |

```bash
rm clockout-release.b64
```

Secrets are not printed by the workflow. Fork pull requests do not receive
secrets and CI does not need them.

### 4.3 Optional local signed builds

Create an untracked `android/key.properties`:

```properties
storeFile=/absolute/path/to/clockout-release.jks
storePassword=...
keyAlias=clockout
keyPassword=...
```

The path is resolved relative to `android/`. Environment variables with the
same names as the CI values (`RELEASE_KEYSTORE_PATH` instead of base64) take
precedence. See [building.md](building.md) section 6.2. Never commit the
keystore, `key.properties` or passwords.

## 5. Versioning and creating a release

`pubspec.yaml` is the single source of truth:

```yaml
version: 1.0.0+1
```

- Format must be `MAJOR.MINOR.PATCH+BUILD` (semantic version plus build
  number). `1.0.0` without `+BUILD` fails validation.
- The GitHub tag must be `v` + the version before `+`. For `1.2.3+4`, use
  `v1.2.3`.
- Android `versionName` comes from Flutter (`1.2.3`) and `versionCode` from the
  build number (`4`). Do not edit versions in `android/app/build.gradle.kts`.
- A mismatched tag, or a manual version input that does not match
  `pubspec.yaml`, fails in `verify` before any build. Use semantic versioning:
  patch for fixes, minor for features, major for breaking changes.

### Steps for a new release

```bash
# 1. Update the version in pubspec.yaml (example: 1.1.0+2)
# 2. Run checks locally
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
# 3. Commit and push to main
git add pubspec.yaml
git commit -m "Release v1.1.0"
git push origin main
# 4. Wait for CI to pass, then tag the same commit and push the tag
git tag -a v1.1.0 -m "Clockout Timer v1.1.0"
git push origin v1.1.0
```

The tag push starts the Release workflow. When it succeeds, the repository
**Releases** page shows `Clockout Timer v1.1.0` with generated notes and the
APK, AAB and checksum files. The run page also has a `release-artifacts`
artifact (30 days).

Do not move or reuse a tag that already has a release. To rebuild, delete the
existing GitHub Release (or bump the version and push a new tag). If only the
publish step failed before a release existed, re-run the failed jobs from the
workflow run page.

### Manual draft / test release

GitHub → **Actions → Release → Run workflow**:

- Leave `version` blank to use `pubspec.yaml`, or enter the exact same version
  (for example `1.0.0`).
- A manual run always creates or updates a **draft** release.
- Without secrets, artifacts are labeled `DEBUG-SIGNED` and the body warns
  that they are not production-ready.
- With secrets, the draft is signed and uses the normal file names. Publish
  the draft manually from **Releases → Drafts** when you are satisfied.

## 6. APK vs AAB and Google Play

- **APK** (`universal`, `arm64-v8a`, `armeabi-v7a`, `x86_64`): install
  directly on a device or share outside the Play Store.
- **AAB** (`ClockoutTimer-<version>-release.aab`): upload format for Google
  Play Console; it cannot be installed directly on a device.

The workflow does not submit to Google Play and does not create a Play
Console listing, upload key or Play App Signing setup. Upload the AAB manually
in Play Console with your upload key; Play App Signing handles final signing
for Play-distributed builds.

## 7. What is automated and what is manual

| Step | Automated? | Where |
| --- | --- | --- |
| Format, analyze, tests | Yes | Locally and in CI/Release `verify` |
| Version/tag match and duplicate-release check | Yes | Release `verify` |
| Debug APK build | Yes | CI |
| Signed universal APK, per-ABI APKs, AAB | Yes, with secrets | Release `build` |
| Signature, version and ABI checks | Yes | Release `build` |
| SHA-256 checksums | Yes | Release `build` |
| Generated release notes and release creation | Yes, after checks pass | Release `publish` |
| Create GitHub repository / enable Actions | No | GitHub website |
| Create keystore, add four secrets | No | Your machine and GitHub Settings |
| Update version, commit, push tag | No | You, with Git commands |
| Publish a manual draft | No | GitHub website |
| Upload AAB to Google Play | No | Google Play Console |
| Install and test the notification on a device | No | Android device/emulator |

## 8. Troubleshooting

- **"pubspec.yaml version must be MAJOR.MINOR.PATCH+BUILD"**: add or fix
  `version:` in `pubspec.yaml`.
- **"Tag ... does not match pubspec.yaml version"**: update `pubspec.yaml` to
  the tag version (or push the matching tag), commit and push again.
- **"A GitHub Release already exists for ..."**: delete that release, or bump
  the version and push a new tag. Manual runs only update drafts.
- **Tag release fails on signing**: add all four secrets from section 4.2;
  check the base64 has no line breaks and the alias/passwords are correct.
- **403 creating a release**: check repository/organization workflow token
  permissions (section 3, step 3).
- **Formatting check fails**: run `dart format lib test` locally and commit.
- **Generated notes step fails**: check that the tag exists on GitHub and that
  the repository Actions token can read releases. Re-run the `publish` job.
- **Android build fails**: CI uses Java 17 (Temurin) and Flutter 3.50.4. Use
  the same locally; see [building.md](building.md).
