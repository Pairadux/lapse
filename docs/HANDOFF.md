# Handoff

> Overwrite this file at the end of every work unit, and whenever a session ends or context runs low. Keep it short and current: history lives in git, reasons live in `DECISIONS.md`, the plan lives in `ROADMAP.md`. Verify what it says against the code and `git` before acting on it.

**Last updated:** 2026-12-17 · **Phase:** 1 — Key bugs & usability (approved as a phase)

## Where things stand
- Phase 0 is done (#193, #194). Phase 1: P1-01 (#195), P1-02 (#196), and P1-10 are done; P1-03 is in review.
- The P1-02 server migration is applied: server reviews and summaries were wiped and `min_app_version` is 0.6.1. Re-uploading the corrected history waits on the owner running the app signed in and pressing "Sync now" (not confirmed yet).
- `pubspec.yaml` is at **0.6.1+7, unreleased**. Don't run `just bump` without the owner's OK — it tags, which publishes a release.
- The `main` ruleset requires a PR, rebase-merge, and a green `check` (see DECISIONS).
- Owner's devices: Linux desktop + iPhone. The owner is enrolling in the Apple Developer Program; TestFlight signing and upload wait on that (P1-11).

## Active work
- Branch `fix/server-pull-cursor` (P1-03) — PR open; the server migration is **not applied yet**.
  - Client: `SyncPullService` filters on `server_updated_at` (`DatabaseConstants.colServerUpdatedAt`) with a 5-minute overlap (`_cursorOverlap`); reviews now advance the cursor too; `updated_at` still decides conflicts. `SyncAdapter.fromSupabaseRow` drops `server_updated_at` (not in SQLite).
  - Server: `supabase/migrations/20261217182905_add_server_updated_at.sql` adds the column, trigger, and `(user_id, server_updated_at)` indexes to decks, cards, reviews, and session summaries. No RLS change. It's a single transaction, so a failure leaves the database untouched.
  - Tests: four new regression tests in `sync_pull_service_test.dart` (offline-created deck, late-uploaded review, reviews advancing the cursor, overlap window) fail on the old cursor; the adapter test checks the column is dropped.

## Next step
1. Owner OK → dry-run then apply: `npx supabase db push --remote --dry-run` should list only `20261217182905_add_server_updated_at.sql`; then `just db-push`. Verify read-only: `npx supabase db query --remote --read-only "select table_name from information_schema.columns where column_name = 'server_updated_at'"` should return four rows.
2. Merge the P1-03 PR right after applying. Until this client runs, a 0.6.1 build's **pulls fail** (it doesn't know the new column); pushes still work and nothing is lost.
3. Next item: **P1-04** (sync can get permanently stuck: poison-pill rows, the 10K review cap, CSV import validation), overview first. Also a server migration.

## Open questions for the owner
- None. Waiting on: the "Sync now" result after the P1-02 re-upload, and P1-11 (Apple enrollment + TestFlight setup).

## Gotchas
- **Migrations go through `db push` only**, never just the SQL editor; otherwise the history doesn't record them and a later push re-runs them. If something was applied by hand, record it with `npx supabase migration repair --status applied <version>`.
- Supabase CLI is 3.x (via `npx`) and this checkout is linked. Commands target the local Docker stack unless given `--remote`; the `just db-*` recipes pass it where needed. `npx supabase db query --remote --read-only "..."` inspects server data safely.
- Merging: only `gh pr merge --rebase` works (the ruleset blocks squash), and the `check` job must be green.
- `flutter analyze` reports `deprecated_member_use` infos (34 as of P1-03) until P1-09; use `--no-fatal-infos` (CI does). New files that import `material.dart` add one each.
- Never read or commit `env.json` (Supabase secrets); its shape is in `env.example.json`.
- Riverpod 3 throws if `ref` is used in `dispose()`. Capture what you need in `initState`.
- go_router's `context.pop()` is imperative and ignores `PopScope`; only system back (`maybePop`) is intercepted.
- Widget tests run on a desktop host, so `isDesktop` is true: the study screen shows rating buttons and accepts Space / 1–4 keys rather than swipes.
- The pull tests' fake `gt()` compares timestamps as strings, so fake rows and cursors must use the same ISO format (the helpers use UTC `…Z`).
- The v6 migration test builds a v5 database from `DatabaseConstants.createStatements`. If a future version changes the schema, that test needs its own v5 DDL.
- Sync tests print stack traces on purpose (failure-path tests); "All tests passed!" is the signal.
- GitHub's macOS arm64 runners are short on capacity; iOS compile checks may queue for a long time or be cancelled without running. PRs touching `ios/` or `pubspec.*` trigger one.
- The TestFlight signing and upload path is unverified until P1-11. See "If the first upload fails" in `docs/setup/testflight.md`.
- The local-only branch `feat/note-card-rework` is kept as reference for the paused note/card plan. Don't delete it.
