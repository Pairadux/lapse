# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-20 (import unit 3 in review) · **Phase:** 2 — Toward 1.0 (started 2026-12-20; every item needs the owner's OK before work starts)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1 done: P1-01 (#195), P1-02 (#196), P1-03 (#197), P1-04 (#199, #200, #201), P1-05 (#202), P1-06 (#203), P1-07 (#204), P1-10, P1-15 (#208), P1-16 (#207), P1-17 (#206), P1-18 (#209), P1-13 (#211), P1-09 (#212). The integration smoke test is merged (#205). All server migrations, including `prune_reviews` (applied 2026-12-18), are applied and recorded in the migration history.
- **Phase 1 leftovers:** P1-12 verify nested-deck back navigation (mobile; needs a phone). Owner-blocked: P1-11 (Apple enrollment), P1-14 (Realtime check after sign-in). The owner started Phase 2 with these open (DECISIONS).
- **Android (P1-18):** CI builds the APK (`android.yml`), but **nothing has been published**: the owner hasn't created the upload key yet (no bandwidth; they'll do it when Android work comes up). Every step, including what to send the tester (the owner's brother): **`docs/setup/android.md`**. When the owner asks how to get Lapse on Android, point them there.
- `flutter-release-check.yml` (Mondays 15:00 UTC) fails once Flutter 3.52 is stable, which emails the owner; then remove `GradientBox` (Phase 2 Engineering item). It passed when run by hand on 2026-12-20 (stable 3.50.3).
- 2026-12-17 desktop run (real data): the local v6 migration worked (23 reviews now rated 1–4 with UTC times, all pending upload). **Sync didn't run:** the saved session had expired, so the owner must sign in again in Settings. A pre-migration backup is at `~/.local/share/co.lapseapp.lapse/lapse.db.bak-pre-v6-2026-12-17` (safe to delete once the re-upload is confirmed).
- Server state: 0 reviews, 0 session summaries, `min_app_version` 0.6.1, 16 decks, 215 cards (as of 2026-12-17; nothing has synced since).
- `pubspec.yaml` is at **0.6.1+7, unreleased**. Don't run `just bump` without the owner's OK — it tags, which publishes a release.
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop (Hyprland, Wayland; runs Lapse from source, not installed) + iPhone. The owner's brother will test on Android. TestFlight signing and upload wait on Apple enrollment (P1-11).

## Active work
- **PR #216, `feat/import-paste-and-preview`** (import review, unit 3 of 3): drawer → Import opens `ImportScreen` (paste box + Paste / Choose file / Copy AI instructions, destination, skip-duplicates switch, live preview, Import). `DeckImportService` is now `parse` → `plan` (read-only) → `commit` (one transaction). `aiImportPrompt` is held equal to `docs/import-format.md` by a test. `just smoke` covers paste → preview → import. Waiting on CI and the owner's OK to merge.
- Units 1 (#214) and 2 (#215) are merged. Once #216 merges, the import review item is done apart from checking it on the iPhone (needs TestFlight, P1-11): the clipboard permission prompt, the file picker with the `json` / `csv` / `tsv` / `txt` filter, and the paste box with the keyboard up.

## Next step
1. Merge #216 after the owner's OK, then mark the import item done in ROADMAP (leaving the iPhone check as a note under P1-11).
2. Pick the next Phase 2 item with the owner; each needs its own OK. Candidates noticed during import work:
   - A single Enter in the card editor renders as a space (`MarkdownBody` keeps soft line breaks off). Users likely expect a new line.
   - The deck list says "1 cards" (pluralisation).
   - Import compares fronts exactly; the card editor's duplicate check ignores case.
3. Waiting on the owner, whenever they have time:
   - Android: `just android-keystore`, back up the two files, then an agent publishes and checks the first build (`docs/setup/android.md`).
   - Sign in on desktop so the 23 corrected reviews upload; then confirm them on the server and check P1-14 (Realtime).
   - P1-11: Apple Developer enrollment, then `docs/setup/testflight.md`.
   - Confirm GitHub emails on failed workflow runs (Settings → Notifications → Actions), so the weekly Flutter check can reach them.

## Open questions for the owner
- None blocking. Import decisions are in DECISIONS (2026-12-20, four entries).

## Gotchas
- Gradients: use `GradientBox`, never a `BoxDecoration` gradient, until Flutter 3.52 (see CLAUDE.md, P1-16). To check rendering on Linux, screenshot it — widget tests can't see GPU precision bugs. Linux runs Impeller by default; to compare with Skia, temporarily add `fl_dart_project_set_enable_impeller(project, FALSE);` before `fl_view_new` in `linux/runner/my_application.cc` (don't commit it).
- Reminders are a no-op on Linux (`NotificationService.isSupported`). Unit tests see `defaultTargetPlatform` as Android; use `debugDefaultTargetPlatformOverride` or `TargetPlatformVariant` to test the Linux path.
- **Running the real app for checks: use `just smoke`** (add `--dart-define=SHOT_DIR=<dir>` for screenshots). It sets `XDG_DATA_HOME` to a temp folder, so the app's database and preferences are throwaway, and it leaves out `env.json`, so nothing reaches Supabase. A Lapse window opens on the owner's desktop for ~2 minutes (first build is slower). Never run `main()` against the real data folder without a backup: startup migrates and purges the local database.
- The AI prompt exists twice on purpose: `aiImportPrompt` (app) and the ````text block in `docs/import-format.md`. `ai_import_prompt_test.dart` fails if they differ, so edit both.
- Integration tests don't register a test text input (`IntegrationTestWidgetsFlutterBinding.registerTestTextInput` is false). To type, wrap `tester.enterText` in `tester.testTextInput.register()` / `unregister()`, as the smoke test's import step does. Don't use the clipboard there: on Linux it's the owner's real clipboard.
- Import writes happen inside one `db.transaction`. Inside it, every repository call must get the `txn` (`CardRepository.create` / `getByDeckId`, `DeckRepository.create` / `getOrCreateByPath` accept one); a call that uses the plain database waits for the transaction forever. `DeckImportService` takes the same optional `DatabaseHelper` as the repositories: in tests, pass the test helper to all three.
- In integration tests, wait with `pumpUntil` (it settles 0.5 s after a match): taps during a page transition or while the drawer closes are ignored, and a run without `SHOT_DIR` has no screenshot pauses to hide that.
- In integration tests, drive the study screen with taps (card, then the rating buttons), not key events: keyboard focus drops whenever the real window loses OS focus, e.g. when the owner is typing elsewhere. Screenshots come from `debugLayer.toImage` (see `shot()` in the smoke test); capturing the window with `grim` is unreliable on the owner's multi-monitor Hyprland setup.
- End a study session normally before an integration test finishes, and wait for `StudySessionScreen` itself to go (not for the deck name: the study app bar shows it too), then pump one more frame. Tearing the app down with the study screen open, or before its post-frame `SyncServiceNotifier.resume()` runs, throws (Phase 2 item to guard it).
- **Migrations go through `db push` only**, never just the SQL editor; otherwise the history doesn't record them and a later push re-runs them. If something was applied by hand, record it with `npx supabase migration repair --status applied <version>`.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked. Login is two-step: `npx supabase login` prints a link (with `session_id=`), then the owner runs `npx supabase login --session <id> --code <code>` in their own terminal. In agent mode, hosted changes (`db push --remote`) refuse to run without `--yes`; pass it only after the owner's OK. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes pass it where needed. `npx supabase db query --remote --read-only "..."` inspects server data safely.
- Android builds only in CI (no Android SDK locally; `enable-android: false` in the owner's Flutter config). Each Android fix costs a ~5-minute CI round; read the whole Gradle error, and check JDK/Gradle/AGP compatibility first (AGP 9 lint needs JDK 21). The `compileSdk` ≥ 36 override in `android/build.gradle.kts` must stay until the four plugins it names are upgraded.
- `release.yml` runs only on `v*` tags, so its P1-13 action bumps (upload-artifact v7, download-artifact v8, action-gh-release v3) are untested until the next release. If that run fails, check those steps first.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- **Two Material libraries (P1-09):** app code imports `package:material_ui/material_ui.dart` (and `cupertino_ui`), never `package:flutter/material.dart`; CI fails on the deprecation info. toastification, flutter_markdown_plus, fl_chart, modern_titlebar_buttons, supabase_flutter, and window_manager still use the legacy library and see the app theme only through `MaterialUiCompatibilityBridge` in `main.dart`, which maps colour scheme, text theme, density, and platform — nothing else. Their types don't mix with ours (`MarkdownStyleSheet.fromTheme` needs the legacy `ThemeData`; use `appMarkdownStyleSheet`). Widget tests have no bridge, so legacy widgets there get the default legacy theme. When all six have migrated, delete the bridge and the legacy import in `markdown_style.dart`.
- `material_ui` is a separate, faster-moving copy of Material: upgrading it can change visual defaults (1.12 lightened Material 3 barriers, which `AppTheme` pins back to 54%). Read its CHANGELOG and compare `just smoke` screenshots before and after. Take both sets in the same session: the window size follows the Hyprland layout and changes between runs. PIL's `getbbox()` on RGBA images checks only alpha; convert to RGB before diffing.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`. Likewise never read `~/.local/share/co.lapseapp.lapse/shared_preferences.json` — it holds the Supabase session.
- Settings sections are indexed by hand (`_sections[n]`, `_navItems`): Account 0, Sync 1, Notifications 2, Data 3, About 4. Keep them in step when adding or removing a section.
- `StudySessionScreen` mirrors the session in its own `_cards` / `_currentIndex`; they must stay in step with `_session` (rating and undo both set `_cards` from a session).
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- go_router's `context.pop()` is imperative and ignores `PopScope`; only system back (`maybePop`) is intercepted.
- Widget tests run on a desktop host, so `isDesktop` is true: the study screen shows rating buttons and accepts Space / 1–4 keys rather than swipes. The test font is wide, so narrow rows (the 220-px Settings sidebar) can overflow in tests that pass in the app.
- The pull tests' fake `gt()` compares timestamps as strings, so fake rows and cursors must use the same ISO format (the helpers use UTC `…Z`).
- The v6 migration test builds its v5 database from the individual table DDL constants (not `createStatements`, which now includes v7 tables). If those tables' DDL ever changes, freeze a copy of the v5 DDL in the test.
- Push tests must inject `SyncRejectionStore(dbHelper: helper)`. The default store uses `DatabaseHelper.instance`, which needs a Flutter engine.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running. PRs touching `ios/` or `pubspec.*` trigger one. PRs touching `android/` or `pubspec.*` also run the Android compile check (~8 min, ubuntu).
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it, or the stash on it (`stash@{0}`, from that work).
