# Android Test Builds (getting Lapse onto an Android phone)

`.github/workflows/android.yml` builds Lapse on GitHub's Ubuntu runners. A manual run signs the APK with the upload key and publishes it as the rolling **`android-test`** pre-release, so testers always use the same link. Nothing Android is installed on the owner's machine; everything below is the terminal plus a browser. Background and the reasons behind each choice: `docs/design/packaging.md` (Android) and `docs/DECISIONS.md` (P1-18).

**Status:** step 1 done; builds published since 2026-12-29; `gh release view android-test` names the latest one's commit. Installed on the owner's brother's phone (2026-12-29).

## 1. Create the upload key (once)
From the repo root, with `gh` logged in:

```bash
just android-keystore
```

It creates a PKCS12 key in `~/.local/share/lapse-android-signing/` (`lapse-upload.jks` and `password.txt`), and stores both as the GitHub secrets `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`. The password is random and never printed. It refuses to run if the key already exists.

- **Back up both files** (e.g. in a password manager). A build signed with a different key can't update an installed one: testers would have to uninstall first and lose anything not yet synced.
- Never commit them (`*.jks` and `key.properties` are gitignored).
- Check: `gh secret list` shows both `ANDROID_KEYSTORE_*` names.

## 2. Publish a build (each time)
```bash
gh workflow run android.yml
gh run watch "$(gh run list --workflow android.yml --limit 1 --json databaseId --jq '.[0].databaseId')"
```
Or on GitHub: Actions → Android → Run workflow (branch `main`). It takes about 8 minutes.

- The **Show the signing certificate** step should print `CN=Lapse` (the upload key, not Android's debug key).
- The [`android-test` pre-release](https://github.com/Pairadux/lapse/releases/tag/android-test) then holds a fresh `lapse.apk`. It's replaced in place, so if publishing fails, testers still find the old one. The page keeps its first publishing date; the title and text name the build, its commit and its date. The version code is the run number, so each build installs over the last.
- An agent can do this step; only step 1 needs the owner.

## 3. Install on the phone (send this to the tester)
1. On the phone, open <https://github.com/Pairadux/lapse/releases/tag/android-test> and download `lapse.apk`.
2. Open it. Android asks to allow installs from the browser: allow it, go back, tap **Install**. If Play Protect warns about an unknown app, choose **Install anyway**.
3. Open Lapse → menu → Settings → Account → sign in with the email and password the owner gave you. Decks then sync. (Sign-ups are off for now, so the owner first adds each tester in the Supabase dashboard: Authentication → Users → Create new user, with a password and auto-confirm.)
4. **Updates:** same link, install the new `lapse.apk` over the old one. Data stays.

## Troubleshooting
- **Run fails at "Decide whether to sign and publish"** saying the secrets aren't set: do step 1.
- **"App not installed" / conflicts with an existing package** on update: the APK was signed with a different key (key lost or regenerated). Sync, uninstall, install the new one.
- **Sign-up fails:** expected while sign-ups are off. Once they're open again and no code arrives, check the Supabase dashboard → Authentication (new sign-ups allowed, email provider and SMTP working).
- **Crashes at launch on Android 12L+:** suspect the desugaring/WindowManager issue in the flutter_local_notifications README ([flutter#110658](https://github.com/flutter/flutter/issues/110658)); the fix there is adding `androidx.window` dependencies in `android/app/build.gradle.kts`.
- **`Received status code 429`** from Maven Central: GitHub's runner was rate-limited. Rerun the failed job (`gh run rerun <id> --failed`).
- **Gradle/AGP/JDK errors after a Flutter upgrade:** compare `android/` with what `flutter create` generates for that Flutter version (versions live in the SDK's `packages/flutter_tools/lib/src/android/gradle_utils.dart`); see DECISIONS 2026-12-20.

- **Publishing fails with a 403:** `main`'s workflow files changed while the build ran. Start a new build from `main`.
- **Publishing fails with a 404 or 422:** the `android-test` pre-release or its tag is gone. Create it once with any file (`gh release create android-test <file> --prerelease --title "Android test build"`), then run the workflow again.

## Not yet checked on a device
The app runs on one phone. Still to try there: updating in place, sign in, sync with another device, a study session, a due reminder, and P1-12 (back navigation after deleting a nested deck).
