# TestFlight Setup (no Mac needed)

`.github/workflows/testflight.yml` builds Lapse on GitHub's macOS runners and uploads it to TestFlight. Until the steps below are done, it only checks that the iOS app compiles. Everything here happens in a browser and the terminal on any machine.

## 1. Enroll in the Apple Developer Program
- Enroll at <https://developer.apple.com/programs/enroll/> (individual, $99/year). Approval can take a day or two.
- Once approved, note your **Team ID**: developer.apple.com → Account → Membership details.

## 2. Register the app's bundle ID
- developer.apple.com → Certificates, IDs & Profiles → Identifiers → **+** → App IDs → App.
- Description: `Lapse`. Bundle ID: **Explicit**, `co.lapseapp.lapse`.
- No extra capabilities are needed (Lapse only uses local notifications).
- If Apple says the bundle ID isn't available, stop and tell the agent — changing it is a small project change.

## 3. Create the app in App Store Connect
- <https://appstoreconnect.apple.com> → Apps → **+** → New App.
- Platform iOS, bundle ID `co.lapseapp.lapse`, SKU anything (e.g. `lapse`).
- The name must be unique across the App Store. If "Lapse" is taken, use something like "Lapse Flashcards" — the home-screen name stays "Lapse".

## 4. Create an App Store Connect API key
- App Store Connect → Users and Access → Integrations → App Store Connect API → Team Keys → **+**.
- Role: **Admin**. Admin is required for the cloud-managed signing certificate the workflow uses.
- Download the `.p8` file. **Apple only lets you download it once.**
- Note the **Key ID** (shown next to the key) and the **Issuer ID** (shown above the key list).

## 5. Add the GitHub secrets
From the repo directory:

```bash
gh secret set APPLE_TEAM_ID --body "<team id>"
gh secret set APP_STORE_CONNECT_KEY_ID --body "<key id>"
gh secret set APP_STORE_CONNECT_ISSUER_ID --body "<issuer id>"
gh secret set APP_STORE_CONNECT_API_KEY < AuthKey_<key id>.p8
```

Then store the `.p8` somewhere safe (a password manager), not in the repo.

## 6. Run it
- **Manual:** GitHub → Actions → TestFlight → Run workflow (or `gh workflow run testflight.yml`).
- **Release:** pushing a `v*` tag (`just bump`, then push the tag) triggers it alongside the desktop release.
- The run's summary says whether it uploaded. The build number is the workflow run number.

## 7. Install on your iPhone
- App Store Connect → your app → TestFlight → Internal Testing → create a group and add yourself. Internal testers don't need Beta App Review.
- Install the **TestFlight** app on the iPhone and accept the invite. New builds show up after Apple finishes processing (usually 10–30 minutes).
- TestFlight builds expire after **90 days**, so ship a build at least that often.
- Reinstalling or updating through TestFlight keeps the app's local data.

## If the first upload fails
The signing and upload steps can't be tested until the membership exists. Look for these first:
- **Signing or certificate errors:** the API key must have the Admin role.
- **"Missing purpose string" (ITMS-90683):** a plugin references a protected API (often the photo library through `file_picker`). Fix by adding the usage description to `ios/Runner/Info.plist` or by excluding that part of the plugin.
- **Privacy manifest warnings (ITMS-91053):** Apple emails these after upload. Fix by adding a `PrivacyInfo.xcprivacy` if they block processing.
