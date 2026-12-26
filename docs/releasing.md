# Release Guide

This guide covers CI, signed Android builds, GitHub Releases, and the manual
steps that only you can do. Commands are written as instructions for you to run
when you choose. Nothing here pushes tags, creates a public release, or submits
to Google Play automatically.

For local setup, manual command line builds without Android Studio, debug
builds, and how to download a release APK from GitHub Actions, see
[building.md](building.md).

## 1. Current state (what is already configured)

- Default branch: `main`.
- CI workflow: `.github/workflows/ci.yml`. Runs on pull requests and pushes to
  `main`/`master`. It checks formatting (`dart format --output=none
  --set-exit-if-changed lib test`), runs `flutter analyze` and `flutter test`,
  builds a debug APK (`flutter build apk --debug`) and uploads it as an
  artifact. The job token is read-only (`contents: read`).
- Release workflow: `.github/workflows/release.yml`. Runs on version tags
  `v*.*.*` and on manual dispatch. It validates the tag/version against
  `pubspec.yaml`, runs format/analyze/test, builds the release APK and AAB,
  and creates the GitHub Release only after those steps pass.
- Flutter is pinned to `3.50.4` (Dart 3.14.4), which matches the project SDK
  constraint `^3.14.4`. Third-party actions are pinned to full commit SHAs with
  version comments.
- Android signing in `android/app/build.gradle.kts`:
  - Before this release setup, the release build type always used the Android
    debug signing key (`signingConfigs.getByName("debug")`). A debug-signed
    `flutter build apk --release` therefore worked locally but was **not**
    production-signed.
  - Now Gradle looks for release signing values in environment variables
    (`RELEASE_KEYSTORE_PATH`, `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS`,
    `RELEASE_KEY_PASSWORD`) and then in an untracked `android/key.properties`
    file. If all four are present, the `release` signing config is used.
  - If they are missing, local release builds still fall back to the debug key
    so development is not blocked. The release workflow **fails before
    building** on a tag push unless all four secrets exist, so a tag never
    publishes a debug-signed build as a production release.
  - A manual dispatch without secrets is allowed only as a clearly labeled
    **draft** release whose artifacts are named `DEBUG-SIGNED` and whose body
    says they are not production-ready.
- No keystore, password, token, or `key.properties` is committed.
  `.gitignore` excludes `/android/key.properties`, `*.jks`, `*.keystore`,
  `*.p12`.
- No GitHub repository is assumed to exist, and Actions are not assumed to be
  enabled.

## 1.1 Push checklist (run locally before you push)

These commands are for you to run. They do not push anything until you run the
final `git push`.

```bash
flutter pub get
dart format lib test
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
git status --short
```

Confirm before committing:

- `git status --short` does not list `android/key.properties`, any `.jks`,
  `.keystore` or `.p12` file, `android/local.properties`, or build output such
  as `build/` or `android/build/`.
- No signing password, keystore base64 text, or token is in any tracked file.
- The version in `pubspec.yaml` is the version you want on GitHub (the release
  workflow checks `v<version>` tags against it).

Then commit and push to your repository:

```bash
git add -A
git commit -m "Add count-up mode, concurrent timers and notification controls"
git push -u origin main
```

A push to `main` starts the **CI** workflow. Open the repository **Actions**
tab to see the format, analyze, test and debug APK steps. The **Release**
workflow only runs for `v*.*.*` tags or manual dispatch (see section 4).

## 2. One-time setup checklist (GitHub website and local Git)

1. **Create a GitHub repository** (if you have not already):
   - GitHub → **New repository** → choose the owner and name → create it
     without adding a README or `.gitignore` (this project already has them).
2. **Connect and push the local repository** (only when you choose):
   ```bash
   git remote add origin https://github.com/<your-account>/<repo>.git
   git branch -M main
   git push -u origin main
   ```
3. **Confirm GitHub Actions is enabled**:
   - Open the repository → **Actions** tab. If prompted, click
     **I understand my workflows, go ahead and enable them**.
   - If you use an organization, check that organization policy allows
     Actions and the third-party actions used below: `actions/checkout`,
     `actions/setup-java`, `subosito/flutter-action`,
     `actions/upload-artifact`, `actions/download-artifact`,
     `softprops/action-gh-release`.
4. **Check workflow permissions**:
   - Repository → **Settings** → **Actions** → **General** →
     **Workflow permissions**.
   - The workflows declare least privilege themselves: the default is
     `contents: read`, and only the `publish` job in `release.yml` requests
     `contents: write` so the built-in `GITHUB_TOKEN` can create a release.
   - If your organization restricts tokens to read-only at the org level,
     release creation will fail with a 403. In that case change the
     repository/organization setting to allow workflows to write repository
     contents, or rely on the read-only jobs for CI and create releases
     manually. No personal access token is required by these workflows.

## 3. Release signing setup (required for production releases)

Android uses different keys for different jobs. They are **not
interchangeable**:

- **Direct-install APK key**: the key that signs the APK users install
  directly (for example from a GitHub Release). You control and back up this
  key. Users can only install updates signed with the same key.
- **Play Console upload key**: the key that signs the AAB uploaded to Google
  Play. If **Play App Signing** is enabled (the default for new apps), Google
  keeps the app signing key and re-signs artifacts; you keep the upload key and
  can reset it through Play Console if it is lost.

A single keystore can be used as both your direct-install key and your Play
upload key, but know which role it plays. Keep backups in a safe place; losing
a direct-install key prevents updates to already installed apps.

### 3.1 Create the keystore (you run this; do not commit it)

```bash
keytool -genkeypair -v -keystore clockout-release.jks -keyalg RSA -keysize 4096 \
  -validity 10000 -alias clockout
```

Store `clockout-release.jks` outside the repository. Never commit it.

### 3.2 Add repository secrets in GitHub (never paste values into chat)

Create the base64 copy locally:

```bash
base64 -w0 clockout-release.jks > clockout-release.b64
```

Then in GitHub: **Settings** → **Secrets and variables** → **Actions** →
**New repository secret**. Add these four secrets:

| Secret name | Value |
| --- | --- |
| `RELEASE_KEYSTORE_BASE64` | contents of `clockout-release.b64` |
| `RELEASE_KEYSTORE_PASSWORD` | keystore password |
| `RELEASE_KEY_ALIAS` | key alias (for example `clockout`) |
| `RELEASE_KEY_PASSWORD` | key password |

Delete `clockout-release.b64` after adding the secret. Secrets are not printed
by the workflow. Pull requests from forks do not receive secrets, and CI does
not need them.

### 3.3 Optional local signed builds

For local signed release builds, create an untracked `android/key.properties`:

```properties
storeFile=/absolute/path/to/clockout-release.jks
storePassword=...
keyAlias=clockout
keyPassword=...
```

The path is resolved relative to the `android/` project directory. Environment
variables with the same names as the secrets (with `RELEASE_KEYSTORE_PATH`
instead of base64) take precedence over this file. Do not add this file to
Git.

## 4. Versioning and creating a release tag

`pubspec.yaml` holds the version, for example:

```yaml
version: 1.0.0+1
```

The release tag must be `v` + the version before `+`. For `1.0.0+1`, the tag is
`v1.0.0`. The workflow reads `pubspec.yaml` and fails if the tag does not
match, or if the manual-dispatch version input does not match.

To release a new version (run only when you decide to release):

```bash
# 1. Update version in pubspec.yaml (for example 1.1.0+2)
# 2. Commit and push to the default branch
git add pubspec.yaml
git commit -m "Release v1.1.0"
git push origin main

# 3. Wait for CI to pass, then create and push the tag
git tag -a v1.1.0 -m "Clockout Timer v1.1.0"
git push origin v1.1.0
```

Pushing the tag starts the **Release** workflow. Do not push a tag until the
version in `pubspec.yaml` and the signing secrets are ready.

### Manual draft / test release

GitHub → **Actions** → **Release** → **Run workflow**:
- Leave `version` blank to use `pubspec.yaml`, or enter the matching version.
- Manual runs always create a **draft** release. Without signing secrets, the
  artifacts are named `ClockoutTimer-<version>-DEBUG-SIGNED.*` and the release
  body says they are not production-ready. With signing secrets, the draft is
  signed and labeled `release`.

## 5. What happens in the Release workflow

1. `verify` (read-only): validates tag/version, checks formatting, runs static
   analysis, runs the full test suite.
2. `build` (read-only): checks the four signing secrets. On a tag push, missing
   secrets stop the workflow immediately. Otherwise it decodes the keystore to
   a temporary runner file, builds `flutter build apk --release` and
   `flutter build appbundle --release`, and uploads:
   - `ClockoutTimer-<version>-release.apk` (or `-DEBUG-SIGNED.apk`) for direct
     installation.
   - `ClockoutTimer-<version>-release.aab` (or `-DEBUG-SIGNED.aab`) for Google
     Play Console.
3. `publish` (`contents: write`, the only job with write access): downloads the
   artifacts and creates the GitHub Release using `GITHUB_TOKEN` and
   `softprops/action-gh-release`. No personal access token is needed.

## 6. Where to find results

- Workflow runs: repository → **Actions** → select **CI** or **Release** →
  open the run → job logs.
- Build artifacts: the run page → **Artifacts** section (`debug-apk`,
  `release-artifacts`; retention 7 days for CI and 30 days for release).
- GitHub Release and downloaded files: repository → **Releases**. Attach both
  APK and AAB to the release created from the tag. Draft releases are under
  **Releases** → **Drafts** until you publish them in the GitHub website.

## 7. What is automated and what is manual

| Step | Automated? | Where |
| --- | --- | --- |
| Format, analyze, tests | Yes | `dart format`, `flutter analyze`, `flutter test` locally and in both workflows |
| Debug APK build | Yes | `flutter build apk --debug` locally and in CI |
| Signed release APK/AAB build | Yes, when inputs exist | `flutter build apk --release` / `flutter build appbundle --release` with env or `key.properties` |
| Keystore decode in CI | Yes | `build` job, from `RELEASE_KEYSTORE_BASE64` |
| Version/tag match check | Yes | `verify` job |
| Create GitHub Release | Yes, after checks and builds pass | `publish` job with `GITHUB_TOKEN` |
| Create GitHub repository | No | GitHub website |
| Enable Actions / check workflow permissions | No | GitHub repository Settings |
| Create signing key, add secrets | No | Your machine and GitHub **Settings → Secrets and variables → Actions** |
| Commit version bump, push tag | No | You, with Git commands |
| Publish a draft release | No | GitHub website |
| Upload to Google Play | No | Google Play Console (separate) |

## 8. Artifacts and Google Play

- **APK** (`app-release.apk` / `ClockoutTimer-<version>-release.apk`): a direct
  installation package. Use it for sideloading or direct distribution.
- **AAB** (`app-release.aab` / `ClockoutTimer-<version>-release.aab`): the
  Android App Bundle format accepted by Google Play Console. It is **not**
  directly installable on a device.
- This workflow does **not** submit to Google Play or any app store, and it
  does not create a Play Console listing, upload key, or Play App Signing
  setup. Play submission is a separate manual step using the AAB from the
  release. Upload the AAB with your Play upload key; Google Play App Signing
  then handles the final signing for Play-distributed builds.

## 9. Troubleshooting

- **Release workflow fails with "Tag ... does not match pubspec.yaml"**: update
  `version:` in `pubspec.yaml` to match the tag, commit, push, and re-tag.
- **Tag release fails on signing**: add all four secrets from section 3.2.
  Without them, tag releases intentionally stop instead of publishing a
  debug-signed build.
- **403 creating a release**: check repository/organization workflow
  permissions (section 2, step 4).
- **Formatting check fails**: run `dart format lib test` locally and commit.
- **Format check passes locally but fails in CI**: both use Dart 3.14.4 from
  Flutter 3.50.4; verify your local `flutter --version`.
- **Android build fails**: CI uses Java 17 (Temurin) and Flutter 3.50.4. Locally
  use a JDK 17+ installation (for example Android Studio's bundled JDK).
