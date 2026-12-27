# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-27 (end of session) · **Phase:** 2 — Toward 1.0 (started 2026-12-20; every item needs the owner's OK before work starts)

## Where things stand
- **Fixes from the 2026-12-21 review:** P2-01 to P2-09 are done (#222 to #227, #229, #230, #232, #234). P2-10 is in progress. Left after it: P2-11. After those come the 1.0 features, P2-12 on.
- **Checks on `main`:** analyzer clean, 354 app tests, 18 server-rule tests (`just test-db`), and `just smoke` all pass.
- **Not checked yet:** deleting all study data while signed in, against the live server (P2-08); two real devices syncing (P2-02 to P2-05, and P2-08's delete reaching the other device); and a phone (P2-03's upload when leaving the app, P2-10). The phone waits on P1-11.
- **Server:** every migration is applied, the latest being `delete_all_study_data` (2026-12-27). It holds 16 decks, 215 cards, 0 reviews and 0 session summaries; `min_app_version` is 0.6.1.
- **The owner's desktop is signed out** (the session expired before 2026-12-17), and its real database hasn't been opened with P2-06's code yet. It holds 23 reviews waiting to upload, which the local v8 migration corrects at the next start. The owner doesn't need them kept (2026-12-22), so they can be wiped if they get in the way. Backups next to `~/.local/share/co.lapseapp.lapse/lapse.db`: `.bak-pre-v6-2026-12-17` and `.bak-pre-v8-2026-12-22`; both can go once the reviews have reached the server.
- **Phase 1 leftovers:** P1-12 (nested-deck back navigation; needs a phone, not reproduced in a widget test), P1-11 (Apple enrollment) and P1-14 (Realtime, after sign-in).
- **Android (P1-18):** CI builds the APK, but nothing has been published: the owner hasn't created the upload key yet. Every step, including what to send the tester (the owner's brother), is in `docs/setup/android.md`; point the owner there when they ask.
- `flutter-release-check.yml` (Mondays 15:00 UTC) fails once Flutter 3.52 is stable, which emails the owner; then remove `GradientBox` (ROADMAP, Engineering).
- `pubspec.yaml` is at **0.6.1+7, unreleased**. Don't run `just bump` without the owner's OK: it tags, which publishes a release.
- Owner's devices: Linux desktop (Hyprland, Wayland; runs Lapse from source, not installed) and iPhone.

## Active work
- **P2-10:** branch `fix/rate-long-cards`, pushed, docs only: no code and no PR yet. The approach is agreed with the owner, so build it without asking again. The merge needs its own OK.

## Next step
1. **Build P2-10** (what and why: DECISIONS, 2026-12-27). On phones only:
   - **Shrink to fit:** a card side whose text doesn't fit is shown at the largest size that does, from the normal 24 px down to 15 px.
   - **If it still doesn't fit** (long lists with the phone sideways): it scrolls at 15 px. A swipe that starts at the end and goes up is Easy; one that starts at the top and goes down is Again. A swipe that starts anywhere else only scrolls, even if it reaches the edge.
   - **No rating buttons on phones, in any form.**

   Where and what to watch out for:
   - `_buildCardContent` in `study_session_screen.dart` lays out both sides; `SwipeableCard` holds the swipe. Its pan loses to the card's `SingleChildScrollView` only when the content overflows, so a card that fits needs no gesture change.
   - `isDesktop` reads `dart:io`'s `Platform`, so widget tests always get the desktop layout. Add a way to turn on the touch layout in tests, such as an optional constructor parameter, and test all four swipes on a long card.
   - `MarkdownStyleSheet.textScaler` doesn't scale list bullets, so lists stay tall. Scale through `MediaQuery` as well, or set the font sizes. Keep the phone's own text-size setting in effect.
   - Shrinking changes where lines wrap, so a fixed scale like `FittedBox` isn't enough: the size has to be found by laying the text out.
   - Code blocks and tables scroll sideways in their own scroll view, which takes left and right swipes that start on them. Not discussed with the owner; check it, and raise it if it's a problem.
   - Widget tests use a font with square letters: about right for Japanese, too wide for English.
   - A real phone check waits on P1-11. Until then, use a phone-sized window or test view.
2. **When the owner has signed in on the desktop** (they'll open the app from `main` once, then sign in, from home; not urgent; since P2-09 the home screen should show the warning icon until then): check on the server that 23 reviews arrived, 8 of them in state 0 (new), and check P1-14 (Realtime). The Supabase docs say `realtime.send` fails when today's partition is missing, and that a client connecting creates it, which may explain P1-14's `MissingPartition` error.
3. Waiting on the owner, whenever they have time:
   - Android: `just android-keystore`, back up the two files, then an agent publishes and checks the first build (`docs/setup/android.md`).
   - P1-11: Apple Developer enrollment, then `docs/setup/testflight.md`.
   - Confirm GitHub emails on failed workflow runs (Settings → Notifications → Actions), so the weekly Flutter check can reach them.

## Open questions for the owner
- Minor: should import's duplicate check ignore case, like the card editor's? Left as is until the owner says.

## Gotchas
- **Closing the window on Linux:** `window_manager` disconnects Flutter's own close handler, so `AppLifecycleListener.onExitRequested` never fires. Don't count on saving at exit; write changes when they're made.
- **Testing `SyncServiceNotifier`:** the queue, retries and pausing are unit-tested by overriding `build`, `canSync`, `checkMinVersion` and `transfer` (`sync_service_test.dart`). The real `build` reads Supabase's compile-time defines, so its auth and lifecycle triggers aren't covered. P2-03's upload, P2-05's Sync issues dialog and P2-09's signed-out warning were checked with throwaway tests that passed `--dart-define=SUPABASE_URL=…` and gave `Supabase.initialize` a `MockClient` and a fake session. When one test in `study_session_screen_test.dart` fails, later ones can fail too: `resume()` throws after its provider is disposed (ROADMAP, Engineering). Fix the first failure first.
- **Testing server SQL:** `just test-db` runs the migrations on an embedded Postgres, with small stand-ins for what Supabase provides (`supabase/tests/sync_rules.test.mjs`). It doesn't cover Supabase itself (Auth, Realtime, PostgREST).
- toastification keeps one global overlay. A widget test that shows a toast must let it finish (`settleToasts` in `card_browser_screen_test.dart`), or the next test's toast never appears.
- Gradients: use `GradientBox`, never a `BoxDecoration` gradient, until Flutter 3.52 (see CLAUDE.md, P1-16). To check rendering on Linux, screenshot it — widget tests can't see GPU precision bugs. Linux runs Impeller by default; to compare with Skia, temporarily add `fl_dart_project_set_enable_impeller(project, FALSE);` before `fl_view_new` in `linux/runner/my_application.cc` (don't commit it).
- Reminders are a no-op on Linux (`NotificationService.isSupported`). Unit tests see `defaultTargetPlatform` as Android; use `debugDefaultTargetPlatformOverride` or `TargetPlatformVariant` to test the Linux path.
- **Running the real app for checks: use `just smoke`** (add `--dart-define=SHOT_DIR=<dir>` for screenshots). It sets `XDG_DATA_HOME` to a temp folder, so the app's database and preferences are throwaway, and it leaves out `env.json`, so nothing reaches Supabase. A Lapse window opens on the owner's desktop for ~2 minutes (first build is slower). If it fails with "The log reader stopped unexpectedly", the shell probably has no `WAYLAND_DISPLAY`: set it to the socket in `$XDG_RUNTIME_DIR` (`wayland-1` on 2026-12-22). Integration tests also run with the monitors off and the screen locked (checked with a short probe). Never run `main()` against the real data folder without a backup: startup migrates and purges the local database.
- The AI prompt exists twice on purpose: `aiImportPrompt` (app) and the ````text block in `docs/import-format.md`. `ai_import_prompt_test.dart` fails if they differ, so edit both.
- Integration tests don't register a test text input (`IntegrationTestWidgetsFlutterBinding.registerTestTextInput` is false). To type, wrap `tester.enterText` in `tester.testTextInput.register()` / `unregister()`, as the smoke test's import step does. Don't use the clipboard there: on Linux it's the owner's real clipboard.
- Card text renders as Markdown with `softLineBreak: true` (study card, editor preview), so a single `\n` is a new line, unlike standard Markdown. A new place that renders card text should do the same.
- Import writes happen inside one `db.transaction`. Inside it, every repository call must get the `txn` (`CardRepository.create` / `getByDeckId`, `DeckRepository.create` / `getOrCreateByPath` accept one); a call that uses the plain database waits for the transaction forever. `DeckImportService` takes the same optional `DatabaseHelper` as the repositories: in tests, pass the test helper to all three.
- In integration tests, wait with `pumpUntil` (it settles 0.5 s after a match): taps during a page transition or while the drawer closes are ignored, and a run without `SHOT_DIR` has no screenshot pauses to hide that.
- In integration tests, drive the study screen with taps (card, then the rating buttons), not key events: keyboard focus drops whenever the real window loses OS focus, e.g. when the owner is typing elsewhere. Screenshots come from `debugLayer.toImage` (see `shot()` in the smoke test); capturing the window with `grim` is unreliable on the owner's multi-monitor Hyprland setup.
- End a study session normally before an integration test finishes, and wait for `StudySessionScreen` itself to go (not for the deck name: the study app bar shows it too), then pump one more frame. Tearing the app down with the study screen open, or before its post-frame `SyncServiceNotifier.resume()` runs, throws (Phase 2 item to guard it).
- **Migrations go through `db push` only**, never just the SQL editor; otherwise the history doesn't record them and a later push re-runs them. If something was applied by hand, record it with `npx supabase migration repair --status applied <version>`.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked. Login is two-step: `npx supabase login` prints a link (with `session_id=`), then the owner runs `npx supabase login --session <id> --code <code>` in their own terminal. In agent mode, hosted changes (`db push --remote`) refuse to run without `--yes`; pass it only after the owner's OK. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes pass it where needed. `npx supabase db query --remote --read-only "..."` inspects server data safely. To check privileges with it, use `has_table_privilege(...)`: `information_schema` hides other roles' grants from its read-only role.
- Android builds only in CI (no Android SDK locally; `enable-android: false` in the owner's Flutter config). Each Android fix costs a ~5-minute CI round; read the whole Gradle error, and check JDK/Gradle/AGP compatibility first (AGP 9 lint needs JDK 21). The `compileSdk` ≥ 36 override in `android/build.gradle.kts` must stay until the four plugins it names are upgraded.
- `release.yml` runs only on `v*` tags, so its P1-13 action bumps (upload-artifact v7, download-artifact v8, action-gh-release v3) are untested until the next release. If that run fails, check those steps first.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green. `just smoke 2>&1 | tail` hides a failure behind `tail`'s exit code; check for "All tests passed!".
- **Two Material libraries (P1-09):** app code imports `package:material_ui/material_ui.dart` (and `cupertino_ui`), never `package:flutter/material.dart`; CI fails on the deprecation info. toastification, flutter_markdown_plus, fl_chart, modern_titlebar_buttons, supabase_flutter, and window_manager still use the legacy library and see the app theme only through `MaterialUiCompatibilityBridge` in `main.dart`, which maps colour scheme, text theme, density, and platform — nothing else. Their types don't mix with ours (`MarkdownStyleSheet.fromTheme` needs the legacy `ThemeData`; use `appMarkdownStyleSheet`). Widget tests have no bridge, so legacy widgets there get the default legacy theme. When all six have migrated, delete the bridge and the legacy import in `markdown_style.dart`.
- `material_ui` is a separate, faster-moving copy of Material: upgrading it can change visual defaults (1.12 lightened Material 3 barriers, which `AppTheme` pins back to 54%). Read its CHANGELOG and compare `just smoke` screenshots before and after. Take both sets in the same session: the window size follows the Hyprland layout and changes between runs. PIL's `getbbox()` on RGBA images checks only alpha; convert to RGB before diffing.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`. Likewise never read `~/.local/share/co.lapseapp.lapse/shared_preferences.json` — it holds the Supabase session.
- `AppLoadingIndicator` centers itself, so in a dialog it stretches to the full window height. Use a sized `CircularProgressIndicator` there.
- Settings sections are indexed by hand (`_sections[n]`, `_navItems`): Account 0, Sync 1, Notifications 2, Data 3, About 4. Keep them in step when adding or removing a section.
- `StudySessionScreen` mirrors the session in its own `_cards` / `_currentIndex`; they must stay in step with `_session` (rating and undo both set `_cards` from a session).
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- go_router's `context.pop()` is imperative and ignores `PopScope`; only system back (`maybePop`) is intercepted.
- Widget tests run on a desktop host, so `isDesktop` is true: the study screen shows rating buttons and accepts Space / 1–4 keys rather than swipes. The test font is wide, so narrow rows (the 220-px Settings sidebar) can overflow in tests that pass in the app.
- The pull tests' fake `gt()` compares timestamps as strings, so fake rows and cursors must use the same ISO format (the helpers use UTC `…Z`).
- The v6 migration test builds its v5 database from the individual table DDL constants (not `createStatements`, which now includes v7 tables), and the v8 test builds its v7 database from `createStatements`. If the DDL ever changes, freeze a copy of the old one in each test.
- Push tests must inject `SyncRejectionStore(dbHelper: helper)`. The default store uses `DatabaseHelper.instance`, which needs a Flutter engine.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running. PRs touching `ios/` or `pubspec.*` trigger one. PRs touching `android/` or `pubspec.*` also run the Android compile check (~8 min, ubuntu).
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it, or the stash on it (`stash@{0}`, from that work).
