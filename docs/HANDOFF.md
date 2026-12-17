# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-17 · **Phase:** 1 — Key bugs & usability (approved as a phase)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1: P1-01 (#195), P1-02 (#196), P1-03 (#197), and P1-10 are done; P1-04 is in progress (part a in review). Both server migrations are applied and recorded in the migration history.
- 2026-12-17 desktop run (debug build from `main`, real data): the local v6 migration worked (23 reviews now rated 1–4 with UTC times, all pending upload), and the startup purge removed 5 cards and 2 decks deleted more than 7 days earlier. **Sync didn't run:** the saved session had expired, so the owner must sign in again in Settings. A pre-migration backup is at `~/.local/share/co.lapseapp.lapse/lapse.db.bak-pre-v6-2026-12-17` (safe to delete once the re-upload is confirmed).
- Server state after the migrations: 0 reviews, 0 session summaries, `min_app_version` 0.6.1, 16 decks, 215 cards.
- `pubspec.yaml` is at **0.6.1+7, unreleased**. Don't run `just bump` without the owner's OK — it tags, which publishes a release.
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. The owner is enrolling in the Apple Developer Program; TestFlight signing and upload wait on that (P1-11).

## Active work
- Branch `fix/push-rejected-rows` (**P1-04a**) — PR open, awaiting the owner's OK. Client-only, so no server migration.
  - `lib/core/sync/sync_rejections.dart`: `isRowRejection` (data rejection vs retryable failure), `describeRejection` (user-facing reason), and `SyncRejectionStore` (marks rows rejected, lists them, removes resolved reasons). `sync_rejection_provider.dart` holds `syncRejectionsProvider`, refreshed after every sync.
  - `SyncPushService._pushTable` retries a refused page row by row. `getUnsynced()` in all four repositories now selects only `pending` rows.
  - Local schema **v7** adds `sync_rejections`. `purgeTombstones` also purges rejected deleted rows.
  - Settings → Sync: the "Sync issues" tile (shown when signed in) replaces the old "Sync activity" placeholder.
  - Tests: `sync_rejections_test.dart`, a "rejected rows" group in `sync_push_service_test.dart`, and a purge test in `database_helper_test.dart`.
  - Not checked by hand: the Settings tile needs a signed-in session to appear.

## Next step
1. After the owner's OK, merge P1-04a.
2. **P1-04b** (overview first): replace the server's 10,000-review insert limit with pruning of the oldest reviews past 10,000 per user (a `SECURITY DEFINER` trigger, because clients have no DELETE on reviews), and trim devices to the newest 10,000 at startup. Server migration: dry-run, then the owner's OK.
3. **P1-04c**: CSV import validation (empty sides, card text over 300 characters, deck names over 50) with a skipped-rows report.
4. Still waiting on the owner: signing in on desktop to re-upload the 23 corrected reviews (then confirm on the server and check P1-14 Realtime), and P1-11 (Apple enrollment).

## Open questions for the owner
- None.

## Gotchas
- **Migrations go through `db push` only**, never just the SQL editor; otherwise the history doesn't record them and a later push re-runs them. If something was applied by hand, record it with `npx supabase migration repair --status applied <version>`.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes pass it where needed. `npx supabase db query --remote --read-only "..."` inspects server data safely.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` reports `deprecated_member_use` infos (34 as of P1-03) until P1-09; use `--no-fatal-infos` (CI does). New files that import `material.dart` add one each.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`. Likewise never read `~/.local/share/co.lapseapp.lapse/shared_preferences.json` — it holds the Supabase session.
- Running the app headless for checks: `flutter build linux --debug --dart-define-from-file=env.json`, then `timeout 75 build/linux/x64/debug/bundle/lapse > log 2>&1` (a window opens on the owner's desktop). Startup migrates and purges the real local database, so back it up first.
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
