# Release Guide

This document explains how to create and publish releases for the Clockout Timer app.

## Version Management

The app uses semantic versioning (v1.2.3). The version number is defined in `pubspec.yaml`:

```yaml
version: 1.0.0+1
```

When creating a release, update this number to match your release tag.

## Creating a Release

### Option 1: Automated Release (Recommended)

1. **Update the version number** in `pubspec.yaml`:
   ```yaml
   version: 1.2.3+123
   ```

2. **Commit and push your changes** to the main branch:
   ```bash
   git add pubspec.yaml
   git commit -m "v1.2.3"
   git push
   ```

3. **Create and push a tag**:
   ```bash
   git tag v1.2.3
   git push origin v1.2.3
   ```

4. **Watch the release workflow** at `https://github.com/<your-org>/clockout_timer/actions`.
   The release workflow will:
   - Run all checks (format, analyze, test)
   - Build debug and release APKs
   - Build an appbundle
   - Create a GitHub Release with artifacts attached

### Option 2: Manual Draft Release

1. **Trigger the workflow manually** from GitHub:
   - Go to `Actions` → `Release` workflow
   - Click "Run workflow"
   - Enter the version number (e.g., `1.2.3`)
   - Optionally check "Create as draft release"
   - Click "Run workflow"

## GitHub Release Artifacts

After a successful release workflow, your GitHub Release will include:

- **`app-debug.apk`** - Debug build for testing (not for distribution)
- **`app-release.apk`** - Release build for direct installation
- **`app-release.aab`** - App bundle for Google Play Console

### For Google Play Console

The `.aab` (app bundle) file is the correct format for uploading to Google Play.

### For Direct Distribution

The `app-release.apk` can be distributed directly to users, but note that:
- It is not signed with your release key
- It should only be used for testing
- For production distribution, you need to configure signing in GitHub Actions

## Signing Configuration

The release APKs are built with the debug signing key by default. To sign with your release key:

### 1. Configure GitHub Secrets

Add these to your repository's GitHub secrets (`Settings` → `Secrets and variables` → `Actions`):

- **`RELEASE_KEYSTORE`** - Your keystore file (base64 encoded)
- **`RELEASE_KEYSTORE_PASSWORD`** - Keystore password
- **`RELEASE_KEY_ALIAS`** - Key alias
- **`RELEASE_KEY_PASSWORD`** - Key password

### 2. Update the Release Workflow

Update `.github/workflows/release.yml` to use your signing configuration:

```yaml
- name: Configure keystore
  run: |
    echo "${{ secrets.RELEASE_KEYSTORE }}" | base64 -d > release-keystore.jks

- name: Build signed release APK
  run: |
    flutter build apk --release \
      --target=android \
      --dart-define=RELEASE_KEYSTORE=release-keystore.jks
```

### 3. Update Gradle Configuration

In `android/app/build.gradle`, update the release build type:

```gradle
buildTypes {
    release {
        signingConfig {
            storeFile rootProject.file('release-keystore.jks')
            storePassword System.getenv('RELEASE_KEYSTORE_PASSWORD')
            keyAlias System.getenv('RELEASE_KEY_ALIAS')
            keyPassword System.getenv('RELEASE_KEY_PASSWORD')
        }
    }
}
```

## Manual Testing Checklist

Before creating a production release, test:

- [ ] Timer countdown works correctly
- [ ] Negative time displays with minus sign
- [ ] Start/Pause/Reset buttons work
- [ ] Notification permission is requested on Android 13+
- [ ] Ongoing notification appears while timer is running
- [ ] Zero-crossing alert fires once
- [ ] Presets can be created, edited, and applied
- [ ] Theme selection persists across app restarts
- [ ] No crashes in debug or release builds

## Troubleshooting

### Build Fails

Check the workflow logs at `https://github.com/<your-org>/clockout_timer/actions`.

Common issues:
- **Java version mismatch** - Ensure Java 17 is installed
- **Flutter version mismatch** - The workflow uses Flutter 3.22.0; update if needed
- **Gradle sync issues** - Run `flutter pub get` before building

### Release Not Created

- Ensure you pushed a tag starting with `v`
- Check that the workflow has `contents: write` permission
- Verify your branch protection rules don't block the tag push

## Publishing to Google Play

This project does NOT automatically publish to Google Play. To do so:

1. Download the `.aab` file from the GitHub release
2. Use the [Google Play Console](https://play.google.com/console) or the [Fastlane](https://fastlane.tools/) tool
3. Configure your Play Store listing

For automated Play Store publishing, consider using:
- Fastlane's `supply` and `supply` actions
- The Play Developer API