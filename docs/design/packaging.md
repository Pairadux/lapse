# Packaging & Distribution Dependencies

Moved out of `CLAUDE.md` on 2026-12-17. Releases are built by `.github/workflows/release.yml` when a `v*` tag is pushed: Linux (AppImage, deb, rpm, tarball via `fastforge` + `distribute_options.yaml`, each for x86_64 and arm64), macOS, and Windows builds, a GitHub release, then AUR (`lapse-appimage`) and Homebrew tap publishing. `env.json` is generated from GitHub secrets at build time. The version is bumped in a PR (`pubspec.yaml` and a `<release>` entry with real notes in `linux/packaging/co.lapseapp.Lapse.metainfo.xml`), then the merged commit is tagged. `just bump --dry-run` shows the numbers; without it, the recipe pushes straight to `main`.

iOS ships through TestFlight: `.github/workflows/testflight.yml` uploads on the same `v*` tags and on manual runs, and only compile-checks on PRs that touch iOS. One-time setup: [`docs/setup/testflight.md`](../setup/testflight.md).

Android test builds come from `.github/workflows/android.yml` (see Android below). Step-by-step: [`docs/setup/android.md`](../setup/android.md).

## Linux (AUR / generic)
- **Runtime:** `gtk3`, `glib2` (GSettings / title bar theme), `dbus` (theme auto-detection), `sqlite`
- **Build:** `flutter`, `cmake`, `ninja`, `clang`, `pkg-config`, `gtk3` (headers)

- **arm64 (`aarch64`):** built on GitHub's `ubuntu-24.04-arm`. Flutter has no SDK archive for arm64 Linux, so the job clones its `stable` branch; go back to `flutter-action` if one appears. The job fails if a packaged library is aligned for less than 16K pages, which Asahi's kernel needs. `release.yml` also runs on PRs that change it, without publishing, and keeps the packages for a day: `gh run download <run> -n linux-packages-aarch64`.

## macOS
- **Runtime:** none (bundled in the .app) · **Build:** Xcode, CocoaPods

## Windows
- **Runtime:** Visual C++ Redistributable · **Build:** Visual Studio 2022 with the C++ desktop workload

## Android
- **Distribution:** test builds only, for now. A manual run of `android.yml` builds an APK signed with the upload key and replaces the rolling `android-test` GitHub pre-release, so testers keep one download link (install steps in the README). PRs touching `android/` or `pubspec.*` get a debug-signed compile check that's never published. Not on Google Play.
- **Signing:** `just android-keystore` (run once by the owner) creates a PKCS12 upload key (alias `upload`) in `~/.local/share/lapse-android-signing/` and stores it as the `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEYSTORE_PASSWORD` secrets. CI writes `android/key.properties` (gitignored) from them; without that file `build.gradle.kts` signs with the debug key. **Keep a backup:** a build signed with a different key can't update an installed one, so testers would have to uninstall (losing anything not yet synced).
- **Version code:** the workflow's run number, so each build installs over the previous one. A future Play release would have to start above it.
- **Build:** the Android SDK on GitHub's Ubuntu runner, with JDK 21 pinned (AGP 9's lint needs 21; the app targets Java 17). Gradle 9.5.0, AGP 9.3.1 and Kotlin 2.4.20, as `flutter create` generates for Flutter 3.50 (it refuses Gradle below 9.3.1). `android/build.gradle.kts` raises any plugin's `compileSdk` below 36 to 36, because share_plus 7, file_picker 8, flutter_local_notifications 19 and flutter_timezone 4 pin older values than their AndroidX dependencies allow. The owner's machine has no Android SDK, and Android is turned off in their Flutter config (`enable-android: false`).

## iOS
Standard Flutter toolchain; see TestFlight above.
