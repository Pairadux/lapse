# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-18 (end of session) · **Phase:** 1 — Key bugs & usability (approved as a phase)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1 done: P1-01 (#195), P1-02 (#196), P1-03 (#197), P1-04 (#199, #200, #201), P1-05 (#202), P1-06 (#203), P1-07 (#204), P1-10. All server migrations, including `prune_reviews` (applied 2026-12-18), are applied and recorded in the migration history.
- **Remaining Phase 1:** P1-09 material_ui migration, P1-12 verify nested-deck back navigation, P1-13 tooling deprecations, P1-15 Linux window icon, **P1-16 study background gradient** (new: the owner noticed a hard-edged violet triangle in the study screen's bottom-left corner), **P1-17 due reminders throw on Linux** (new: found by the smoke test). Owner-blocked: P1-11 (Apple enrollment), P1-14 (Realtime check after sign-in).
- **2026-12-18 real-app check** (debug build of `main` after #204, sandboxed data, no Supabase), driven by `integration_test/smoke_test.dart`: the drawer shows All cards / Stats / Import / Export / Settings plus the developer section; Stats and Settings open from it; Settings shows only Account, Sync, Notifications, Data, About; in a study session, a card rated Again came back after its 1-minute step, ahead of five unseen cards. Screenshots were reviewed; the only visual issue found is P1-16. Leaving the study session then hit P1-17, so the run reports a failure after all its checks pass.
- 2026-12-17 desktop run (real data): the local v6 migration worked (23 reviews now rated 1–4 with UTC times, all pending upload). **Sync didn't run:** the saved session had expired, so the owner must sign in again in Settings. A pre-migration backup is at `~/.local/share/co.lapseapp.lapse/lapse.db.bak-pre-v6-2026-12-17` (safe to delete once the re-upload is confirmed).
- Server state: 0 reviews, 0 session summaries, `min_app_version` 0.6.1, 16 decks, 215 cards (as of 2026-12-17; nothing has synced since).
- `pubspec.yaml` is at **0.6.1+7, unreleased**. Don't run `just bump` without the owner's OK — it tags, which publishes a release.
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. TestFlight signing and upload wait on Apple enrollment (P1-11).

## Active work
- Branch `test/integration-smoke` — PR open, **waiting for the owner's merge OK**. Not a roadmap item: the owner asked to keep `integration_test` after the smoke run (see DECISIONS).
  - Adds `integration_test` (dev dependency), `integration_test/smoke_test.dart`, and `just smoke`. The PR touches `pubspec.*`, so it also triggers the iOS compile check, which may queue for a long time.
  - The smoke test takes ~90 s, mostly a real 1-minute wait for the learning step. Making it fast is a Phase 2 engineering item.
  - **It fails at the very end until P1-17 is fixed**: ending the study session reschedules reminders, which throws on Linux. Every check before that passes; treat it as P1-17's regression test.

## Next step
1. Owner OK → merge `test/integration-smoke`.
2. Next Phase 1 item — the owner's pick; post the overview first. P1-17 affects the owner's daily driver (and turns `just smoke` green); P1-16 is small and visible; P1-12 needs a mobile check; P1-09 is the largest (no runtime change).
3. Still waiting on the owner: signing in on desktop to re-upload the 23 corrected reviews (then confirm on the server and check P1-14 Realtime), and P1-11 (Apple enrollment).
4. Owner priority for later (Phase 2): making import ready for AI-generated decks — brief in `docs/design/import.md`.

## Open questions for the owner
- None pending. (P1-16: decide whether the intended background is the linear gradient in code or the radial one in `docs/design/ui.md`.)

## Gotchas
- **Running the real app for checks: use `just smoke`** (add `--dart-define=SHOT_DIR=<dir>` for screenshots). It sets `XDG_DATA_HOME` to a temp folder, so the app's database and preferences are throwaway, and it leaves out `env.json`, so nothing reaches Supabase. A Lapse window opens on the owner's desktop for ~2 minutes (first build is slower). Never run `main()` against the real data folder without a backup: startup migrates and purges the local database.
- In integration tests, drive the study screen with taps (card, then the rating buttons), not key events: keyboard focus drops whenever the real window loses OS focus, e.g. when the owner is typing elsewhere. Screenshots come from `debugLayer.toImage` (see `shot()` in the smoke test); capturing the window with `grim` is unreliable on the owner's multi-monitor Hyprland setup.
- End a study session normally before an integration test finishes: tearing the app down with the study screen open makes its post-frame `SyncServiceNotifier.resume()` throw (Phase 2 item to guard it).
- **Migrations go through `db push` only**, never just the SQL editor; otherwise the history doesn't record them and a later push re-runs them. If something was applied by hand, record it with `npx supabase migration repair --status applied <version>`.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked. Login is two-step: `npx supabase login` prints a link (with `session_id=`), then the owner runs `npx supabase login --session <id> --code <code>` in their own terminal. In agent mode, hosted changes (`db push --remote`) refuse to run without `--yes`; pass it only after the owner's OK. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes pass it where needed. `npx supabase db query --remote --read-only "..."` inspects server data safely.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` reports `deprecated_member_use` infos (40 as of the smoke test) until P1-09; use `--no-fatal-infos` (CI does). New files that import `material.dart` add one each.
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
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running. PRs touching `ios/` or `pubspec.*` trigger one.
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it.
