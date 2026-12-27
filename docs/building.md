# Build Guide

This guide explains how to build Clockout Timer yourself. It covers developer
setup, manual builds without Android Studio, debug builds, and release APKs.
It also explains how to get a release APK from GitHub Actions.

Nothing in this guide pushes commits, tags, secrets, or releases. Commands are
shown for you to run when you choose.

## 1. What you need

| Tool | Version or note |
| --- | --- |
| Flutter SDK | `3.50.4` on the `stable` channel (Dart `3.14.4`, matches `pubspec.yaml`) |
| Java (JDK) | 17 or newer (CI uses Temurin 17; Android Studio's bundled JDK also works) |
| Android SDK | Platform + build tools for `compileSdk = 37` |
| Git | Any recent version |
| Android Studio | Optional. Only needed if you want the IDE or Android emulator. All builds work from the command line. |

Disk space: allow about 6–10 GB for Flutter, the Android SDK, Gradle caches,
and build output. The first build downloads Gradle and Android dependencies,
so it needs network access. The app itself makes no network calls at runtime.

## 2. Install the prerequisites

### 2.1 Flutter

Follow the official Flutter install guide for your OS, or install version
`3.50.4` directly:

```bash
git clone https://github.com/flutter/flutter.git -b stable ~/.flutter
git -C ~/.flutter checkout 3.50.4
export PATH="$HOME/.flutter/bin:$PATH"
flutter --version
```

Add Flutter's `bin` folder to your `PATH` in your shell profile so new
terminals keep it. On Windows, use PowerShell and add `C:\src\flutter\bin` to
your `Path`.

### 2.2 Java 17

Install a JDK 17 or newer. Examples:

- Android Studio: use the bundled JDK, for example
  `/home/<user>/.android-studio/jbr` on Linux or
  `/Applications/Android Studio.app/Contents/jbr/Contents/Home` on macOS.
- Command line: install Temurin 17, OpenJDK 17, or your package manager's JDK.

Set `JAVA_HOME`:

```bash
export JAVA_HOME=/path/to/jdk-17
export PATH="$JAVA_HOME/bin:$PATH"
```

### 2.3 Android SDK (command line, no Android Studio)

Install Android command line tools from the Android developer website, then
install the needed packages with `sdkmanager`:

```bash
export ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"

sdkmanager "platform-tools" "platforms;android-37" "build-tools;37.0.0"
sdkmanager --licenses
```

Use the build tools version that matches your installed SDK if `37.0.0` is not
listed; run `sdkmanager --list` to see available versions.

Point Gradle at the SDK. Create `android/local.properties` (this file is
ignored by Git and must not be committed):

```properties
sdk.dir=/home/<user>/Android/Sdk
```

You can also set `ANDROID_HOME` in your environment instead of using
`local.properties`.

### 2.4 Check the setup

From the project root:

```bash
flutter doctor -v
flutter doctor --android-licenses
```

Fix any Android toolchain item shown with a cross or warning before building.

## 3. Get the code and dependencies

```bash
git clone https://github.com/<your-account>/<repo>.git
cd clockout_timer
flutter pub get
```

If you already have the project folder, only run `flutter pub get` from the
project root.

## 4. Run the app during development

Connect an Android device with USB debugging enabled, or start an emulator:

```bash
flutter devices
flutter run
```

`flutter run` builds a debug version and installs it on the selected device.
Use `flutter run -d <device-id>` when several devices are connected.

Useful development commands:

```bash
flutter analyze                 # static analysis
flutter test                    # unit and widget tests
dart format lib test            # format code
dart format --output=none --set-exit-if-changed lib test  # CI format check
```

## 5. Build a debug APK

```bash
flutter build apk --debug
```

Output:

```
build/app/outputs/flutter-apk/app-debug.apk
```

Install it on a connected device or emulator:

```bash
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

The debug APK is signed with the Android debug key. It is for testing only.
Do not distribute it as a production release.

Emulator note (command line only): create and start an emulator with
`sdkmanager "system-images;android-35;google_apis;x86_64"`,
`avdmanager create avd -n clockout -k "system-images;android-35;google_apis;x86_64"`,
and `emulator -avd clockout`. Use an image and ABI that match your machine.

## 6. Build a release APK or AAB

### 6.1 Quick local release build (debug-signed fallback)

```bash
flutter build apk --release
flutter build appbundle --release
```

Outputs:

```
build/app/outputs/flutter-apk/app-release.apk
build/app/outputs/bundle/release/app-release.aab
```

If no release signing values are configured, Gradle falls back to the Android
debug key so local development is not blocked. **A fallback APK is not
production-signed.** Check the signer before you share it (see section 6.4).
The GitHub release workflow refuses to publish a debug-signed build as a
production release.

### 6.2 Build with your release key

Do not commit your keystore or its passwords. Keep the keystore outside the
repository and back it up.

Create a keystore if you do not have one:

```bash
keytool -genkeypair -v -keystore clockout-release.jks -keyalg RSA -keysize 4096 \
  -validity 10000 -alias clockout
```

Gradle reads release signing values from environment variables first, then
from an untracked `android/key.properties` file. All four values must be
present:

```properties
storeFile=/absolute/path/to/clockout-release.jks
storePassword=your-store-password
keyAlias=clockout
keyPassword=your-key-password
```

The `storeFile` path is resolved relative to the `android/` project folder
unless it is an absolute path.

Environment variable alternative:

```bash
export RELEASE_KEYSTORE_PATH=/absolute/path/to/clockout-release.jks
export RELEASE_KEYSTORE_PASSWORD='your-store-password'
export RELEASE_KEY_ALIAS=clockout
export RELEASE_KEY_PASSWORD='your-key-password'
```

Then build:

```bash
flutter build apk --release
flutter build appbundle --release
```

The release build uses the production key when all four values are present.
Use the APK for direct installation and the AAB for Google Play Console. The
AAB cannot be installed directly on a device.

### 6.3 Split APKs per CPU type (optional)

To make smaller APKs for each CPU type:

```bash
flutter build apk --release --split-per-abi
```

Outputs are under `build/app/outputs/flutter-apk/`:

- `app-arm64-v8a-release.apk` — most modern phones (64-bit ARM)
- `app-armeabi-v7a-release.apk` — older 32-bit ARM phones
- `app-x86_64-release.apk` — emulators, Chromebooks and Intel devices

Install only the APK that matches the device CPU type. Run a normal
`flutter build apk --release` (without `--split-per-abi`) to get the universal
`app-release.apk` that contains all supported CPU types.

### 6.4 Verify the signature

Use `apksigner` from the Android build tools:

```bash
"$ANDROID_HOME/build-tools/37.0.0/apksigner" verify --print-certs \
  build/app/outputs/flutter-apk/app-release.apk
```

The certificate owner should be your release key, not `CN=Android Debug`.
Adjust the build-tools version if yours differs.

## 7. Get a release APK from GitHub Actions

You have two options.

### 7.1 Manual draft release (easy test build)

1. Push the code to your GitHub repository on `main` (see
   [releasing.md](releasing.md) section 1.1).
2. Open the repository → **Actions** → **Release** → **Run workflow**.
3. Leave the version input blank to use `pubspec.yaml`, or enter the matching
   version. The version must match `pubspec.yaml`.
4. Run the workflow and wait for `verify`, `build`, and `publish` to finish.
5. Open the run page → **Artifacts** → `release-artifacts`. Download and
   unzip it to get (name suffix `-DEBUG-SIGNED` is added to every file when
   signing secrets are not set):
   - `ClockoutTimer-<version>-universal.apk` — install on any supported device
   - `ClockoutTimer-<version>-arm64-v8a.apk`, `-armeabi-v7a.apk`,
     `-x86_64.apk` — smaller per-CPU APKs
   - `ClockoutTimer-<version>-release.aab` — Google Play upload
   - `ClockoutTimer-<version>-SHA256SUMS.txt` — checksums
   Without secrets the artifacts are debug-signed test builds only.
6. Manual runs create or update a **draft** release. Find it under
   **Releases** → **Drafts** and publish it manually if you want it public.

### 7.2 Tag release (production path)

Tag releases require all four signing secrets in the repository
(`RELEASE_KEYSTORE_BASE64`, `RELEASE_KEYSTORE_PASSWORD`, `RELEASE_KEY_ALIAS`,
`RELEASE_KEY_PASSWORD`). Without them the workflow stops before building.

```bash
# 1. Set the version in pubspec.yaml (for example 1.0.0+1)
# 2. Commit and push to main
git add pubspec.yaml
git commit -m "Release v1.0.0"
git push origin main

# 3. Push a tag that matches pubspec.yaml (v1.0.0 for version 1.0.0+1)
git tag -a v1.0.0 -m "Clockout Timer v1.0.0"
git push origin v1.0.0
```

The tag starts the **Release** workflow. When it succeeds:

- The **Releases** page has a published release with generated notes, the
  universal APK, three per-CPU APKs, the AAB and the SHA-256 checksum file.
- The run page **Artifacts** section also has `release-artifacts`.
- The APKs are ready to install directly, and the AAB is ready for Google Play
  Console.
- If the tag does not match the `pubspec.yaml` version, or signing secrets are
  missing, or a release for that tag already exists, the workflow stops before
  publishing.

See [releasing.md](releasing.md) for how to create the keystore, add repository
secrets, and understand what each workflow step does.

### 7.3 Download a CI debug APK

Every push to `main` (and every pull request) runs the **CI** workflow. It
builds a debug APK and uploads it under the run page → **Artifacts** →
`debug-apk` (kept for 7 days).

## 8. Clean builds and troubleshooting

Clean build output when dependencies or Gradle caches look stale:

```bash
flutter clean
flutter pub get
flutter build apk --release
```

For Gradle-level cache issues you can also remove `android/.gradle/` and
`~/.gradle/caches/` (the latter affects all Android projects on your machine).

Common problems:

| Symptom | Fix |
| --- | --- |
| `flutter: command not found` | Add Flutter's `bin` folder to `PATH` and open a new terminal. |
| `Unable to locate Android SDK` | Set `ANDROID_HOME` or create `android/local.properties` with `sdk.dir=...`. |
| `Android license status unknown` | Run `flutter doctor --android-licenses` and accept. |
| `Unsupported class file major version` or Java error | Set `JAVA_HOME` to JDK 17+ and check `java -version`. |
| `Gradle task assembleRelease failed` | Run `flutter doctor -v`, check the Android SDK packages, then try `flutter clean`. |
| `Tag ... does not match pubspec.yaml` | Make the tag match `v<version before +>` and push the matching `pubspec.yaml`. |
| Release workflow fails on signing | Add all four GitHub secrets listed in [releasing.md](releasing.md). |
| Format check fails in CI | Run `dart format lib test` locally and commit the result. |
| Windows build fails with path errors | Keep the project path short and avoid spaces, or enable long path support. |

## 9. Other platforms

Clockout Timer is built and documented for Android first. The repository also
contains Flutter iOS, macOS, Linux, Windows, and web platform folders.

- **iOS/macOS:** build on a Mac with Xcode. Run `flutter build ios --release`
  (or open `ios/Runner.xcworkspace` in Xcode for signing and archive). iOS
  needs your Apple developer signing setup and does not have the Android
  ongoing-notification or background-action parity. See the platform
  limitations in the [README](../README.md).
- **Desktop (Linux/Windows/macOS):** enable desktop support with
  `flutter config --enable-linux-desktop` (or the matching OS) and run
  `flutter build linux --release` or the matching command for your OS.
- **Web:** `flutter build web` works for basic UI checks, but notifications and
  background behavior differ from Android.
- Automated CI workflows in this repository build Android only.

## 10. Output files at a glance

| Build command | Output |
| --- | --- |
| `flutter build apk --debug` | `build/app/outputs/flutter-apk/app-debug.apk` |
| `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |
| `flutter build apk --release --split-per-abi` | `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`, `app-x86_64-release.apk` |
| `flutter build appbundle --release` | `build/app/outputs/bundle/release/app-release.aab` |
| `flutter build ios --release` | Xcode archive / `build/ios/iphoneos/Runner.app` |
| GitHub Release workflow | `ClockoutTimer-<version>-universal.apk`, per-CPU APKs, `ClockoutTimer-<version>-release.aab`, `ClockoutTimer-<version>-SHA256SUMS.txt` |

Build output is ignored by Git. Do not commit APKs, AABs, keystores,
`android/key.properties`, or `android/local.properties`.
