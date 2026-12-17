# Packaging & Distribution Dependencies

Moved out of `CLAUDE.md` on 2026-12-17. Releases are built by `.github/workflows/release.yml` when a `v*` tag is pushed: Linux (AppImage, deb, rpm, tarball via `fastforge` + `distribute_options.yaml`), macOS, and Windows builds, a GitHub release, then AUR (`lapse-appimage`) and Homebrew tap publishing. `env.json` is generated from GitHub secrets at build time. Bump versions with `just bump`.

iOS ships through TestFlight: `.github/workflows/testflight.yml` uploads on the same `v*` tags and on manual runs, and only compile-checks on PRs that touch iOS. One-time setup: [`docs/setup/testflight.md`](../setup/testflight.md).

## Linux (AUR / generic)
- **Runtime:** `gtk3`, `glib2` (GSettings / title bar theme), `dbus` (theme auto-detection), `sqlite`
- **Build:** `flutter`, `cmake`, `ninja`, `clang`, `pkg-config`, `gtk3` (headers)

## macOS
- **Runtime:** none (bundled in the .app) · **Build:** Xcode, CocoaPods

## Windows
- **Runtime:** Visual C++ Redistributable · **Build:** Visual Studio 2022 with the C++ desktop workload

## Android / iOS
Standard Flutter mobile toolchains. Android release builds are currently signed with the debug key (`android/app/build.gradle.kts`).
