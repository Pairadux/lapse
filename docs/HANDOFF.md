# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-18 · **Phase:** 1 — Key bugs & usability (approved as a phase)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1: P1-01 (#195), P1-02 (#196), P1-03 (#197), P1-04 (#199, #200, #201), P1-05 (#202), and P1-10 are done; P1-06 is in review. All server migrations, including `prune_reviews` (applied 2026-12-18), are applied and recorded in the migration history.
- 2026-12-17 desktop run (debug build from `main`, real data): the local v6 migration worked (23 reviews now rated 1–4 with UTC times, all pending upload), and the startup purge removed 5 cards and 2 decks deleted more than 7 days earlier. **Sync didn't run:** the saved session had expired, so the owner must sign in again in Settings. A pre-migration backup is at `~/.local/share/co.lapseapp.lapse/lapse.db.bak-pre-v6-2026-12-17` (safe to delete once the re-upload is confirmed).
- Server state after the migrations: 0 reviews, 0 session summaries, `min_app_version` 0.6.1, 16 decks, 215 cards.
- `pubspec.yaml` is at **0.6.1+7, unreleased**. Don't run `just bump` without the owner's OK — it tags, which publishes a release.
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. The owner is enrolling in the Apple Developer Program; TestFlight signing and upload wait on that (P1-11).

## Active work
- Branch `feat/app-drawer` (**P1-06**) — PR open.
  - `AppDrawer` (`lib/core/widgets/app_drawer.dart`) on the deck list in every build; `AppScaffold` attaches it only without a back button. Debug tools moved to `DevToolsSection` (renamed from `dev_drawer.dart`).
  - Import/export flows moved to `lib/features/import_export/presentation/import_export_flows.dart`. The drawer closes first and runs them on the screen's context (`Scaffold.of(context).context`), so their dialogs outlive it. Import now schedules a sync push; export failures show a toast.
  - Tests: `test/core/widgets/app_drawer_test.dart`. Not checked by hand, and not yet in a release build.
- The owner asked for a detailed note on making import ready for AI-generated decks: `docs/design/import.md`, listed in ROADMAP Phase 2 as an owner priority.

## Next step
1. Owner OK → merge P1-06.
2. Next Phase 1 item (owner's pick). Remaining: P1-07 settings that do nothing, P1-09 material_ui migration, P1-12 verify nested-deck back navigation, P1-13 tooling deprecations, P1-15 Linux window icon. Overview first.
3. Still waiting on the owner: signing in on desktop to re-upload the 23 corrected reviews (then confirm on the server and check P1-14 Realtime), and P1-11 (Apple enrollment).

## Open questions for the owner
- None.

## Gotchas
- **Migrations go through `db push` only**, never just the SQL editor; otherwise the history doesn't record them and a later push re-runs them. If something was applied by hand, record it with `npx supabase migration repair --status applied <version>`.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked. Login is two-step: `npx supabase login` prints a link (with `session_id=`), then the owner runs `npx supabase login --session <id> --code <code>` in their own terminal. In agent mode, hosted changes (`db push --remote`) refuse to run without `--yes`; pass it only after the owner's OK. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes pass it where needed. `npx supabase db query --remote --read-only "..."` inspects server data safely.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` reports `deprecated_member_use` infos (38 as of P1-06) until P1-09; use `--no-fatal-infos` (CI does). New files that import `material.dart` add one each.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`. Likewise never read `~/.local/share/co.lapseapp.lapse/shared_preferences.json` — it holds the Supabase session.
- Running the app headless for checks: `flutter build linux --debug --dart-define-from-file=env.json`, then `timeout 75 build/linux/x64/debug/bundle/lapse > log 2>&1` (a window opens on the owner's desktop). Startup migrates and purges the real local database, so back it up first.
- `StudySessionScreen` mirrors the session in its own `_cards` / `_currentIndex`; they must stay in step with `_session` (rating and undo both set `_cards` from a session).
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- go_router's `context.pop()` is imperative and ignores `PopScope`; only system back (`maybePop`) is intercepted.
- Widget tests run on a desktop host, so `isDesktop` is true: the study screen shows rating buttons and accepts Space / 1–4 keys rather than swipes.
- The pull tests' fake `gt()` compares timestamps as strings, so fake rows and cursors must use the same ISO format (the helpers use UTC `…Z`).
- The v6 migration test builds its v5 database from the individual table DDL constants (not `createStatements`, which now includes v7 tables). If those tables' DDL ever changes, freeze a copy of the v5 DDL in the test.
- Push tests must inject `SyncRejectionStore(dbHelper: helper)`. The default store uses `DatabaseHelper.instance`, which needs a Flutter engine.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running. PRs touching `ios/` or `pubspec.*` trigger one.
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it.
