# Install on an iPhone from a Mac

Puts Lapse on your own iPhone over a cable, without TestFlight or the paid Apple Developer Program. First done on 2027-01-02 with Xcode 27.3, Flutter 3.50.1 and an iPhone on iOS 27.2.1.

## Once per Mac
- Install Xcode from the App Store, then Flutter and CocoaPods: `brew install --cask flutter && brew install cocoapods`.
- Point the tools at Xcode: `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`, `sudo xcodebuild -license accept`, `sudo xcodebuild -runFirstLaunch`.
- Xcode → Settings → Accounts: sign in with the Apple ID of the project's team.
- Put `env.json` in the repo root (its shape is in `env.example.json`).

## Once per iPhone
- Plug it in, unlock it and tap Trust.
- Turn on Settings → Privacy & Security → Developer Mode and restart.

## Install or renew
```bash
flutter devices
just run --release -d <iphone id>
```
- Keep `--release`: a debug build doesn't open from the home screen.
- The first time, the launch at the end fails with "Could not run", although the app is installed. On the iPhone, trust the certificate under Settings → General → VPN & Device Management, then open Lapse.
- **With a free Apple account, the app stops opening after 7 days.** Run the command again to renew it. Install over the old app: deleting it also deletes reviews and edits that haven't synced.
- Signing in uses the real account, so changes reach the other devices.

## If something fails
- **Xcode can't download the iOS Simulator ("Download failed", code 41):** not needed for a real iPhone; builds work without it.
- **"Font subsetting failed with exit code -9":** macOS blocked a Flutter tool that it hadn't approved yet. Run `font-subset` once from `bin/cache/artifacts/engine/darwin-x64/` in the Flutter folder, then build again.
